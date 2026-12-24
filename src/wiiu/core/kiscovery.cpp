#include "kiscovery.hpp"
#include "klink_common.hpp"

#include <nsysnet.h>
#include <netdb.h>
#include <sys/socket.h>
#include <unistd.h>

#include <cctype>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <utility>

namespace {
std::string urlsResponse;
std::string persistedUrls;
bool nsslInitialized = false;
constexpr size_t MaxResponseBytes = 128 * 1024;
constexpr uint32_t MaxPersistedCacheBytes = MaxResponseBytes + 1024;
constexpr char PersistedCacheKey[] = "kiscovery_cache";

int connectSocket(const std::string &host, uint16_t port) {
    addrinfo hints{};
    hints.ai_family = AF_INET;
    hints.ai_socktype = SOCK_STREAM;
    addrinfo *addresses = nullptr;
    const auto service = std::to_string(port);
    if (getaddrinfo(host.c_str(), service.c_str(), &hints, &addresses) != 0) return -1;

    int connection = -1;
    for (auto *address = addresses; address != nullptr; address = address->ai_next) {
        connection = socket(address->ai_family, address->ai_socktype, address->ai_protocol);
        if (connection < 0) continue;

        if (connect(connection, address->ai_addr, address->ai_addrlen) == 0) break;
        close(connection);
        connection = -1;
    }
    freeaddrinfo(addresses);
    return connection;
}

int base64Value(char character) {
    if (character >= 'A' && character <= 'Z') return character - 'A';
    if (character >= 'a' && character <= 'z') return character - 'a' + 26;
    if (character >= '0' && character <= '9') return character - '0' + 52;
    if (character == '+') return 62;
    if (character == '/') return 63;
    return -1;
}

std::vector<uint8_t> decodeBase64(const std::string &encoded) {
    std::vector<uint8_t> decoded;
    uint32_t accumulator = 0;
    int bits = 0;
    for (const auto character : encoded) {
        if (character == '=') break;
        const auto value = base64Value(character);
        if (value < 0) continue;
        accumulator = (accumulator << 6) | static_cast<uint32_t>(value);
        bits += 6;
        if (bits >= 8) {
            bits -= 8;
            decoded.push_back(static_cast<uint8_t>((accumulator >> bits) & 0xff));
        }
    }
    return decoded;
}

bool addBundleCertificates(NSSLContextHandle context) {
    const char *bundle = klink_ca_bundle();
    if (bundle == nullptr) return false;
    const std::string pemBundle(bundle);
    constexpr char beginMarker[] = "-----BEGIN CERTIFICATE-----";
    constexpr char endMarker[] = "-----END CERTIFICATE-----";
    size_t cursor = 0;
    size_t added = 0;
    while ((cursor = pemBundle.find(beginMarker, cursor)) != std::string::npos) {
        const auto start = cursor + sizeof(beginMarker) - 1;
        const auto end = pemBundle.find(endMarker, start);
        if (end == std::string::npos) return false;
        std::string encoded;
        for (auto index = start; index < end; ++index) {
            if (!std::isspace(static_cast<unsigned char>(pemBundle[index]))) encoded.push_back(pemBundle[index]);
        }
        const auto der = decodeBase64(encoded);
        if (der.empty() || NSSLAddServerPKIExternal(context, der.data(), static_cast<int32_t>(der.size()), 0) != NSSL_ERROR_OK) return false;
        ++added;
        cursor = end + sizeof(endMarker) - 1;
    }
    return added > 0;
}

bool readResponse(int socketHandle, NSSLConnectionHandle sslConnection, std::string &response) {
    char buffer[2048];
    while (response.size() < MaxResponseBytes) {
        int32_t bytesRead = 0;
        if (sslConnection >= 0) {
            const auto result = NSSLRead(sslConnection, buffer, sizeof(buffer), &bytesRead);
            if (result == NSSL_ERROR_ZERO_RETURN) break;
            if (result != NSSL_ERROR_OK) return false;
        } else {
            const auto result = recv(socketHandle, buffer, sizeof(buffer), 0);
            if (result < 0) return false;
            if (result == 0) break;
            bytesRead = static_cast<int32_t>(result);
        }
        if (bytesRead <= 0) break;
        response.append(buffer, static_cast<size_t>(bytesRead));
    }
    return response.size() < MaxResponseBytes;
}

bool sendRequest(int socketHandle, NSSLConnectionHandle sslConnection, const std::string &request) {
    size_t sent = 0;
    while (sent < request.size()) {
        int32_t bytesWritten = 0;
        NSSLError result = NSSL_ERROR_OK;
        if (sslConnection >= 0) {
            result = NSSLWrite(sslConnection, request.data() + sent,
                               static_cast<int32_t>(request.size() - sent), &bytesWritten);
        } else {
            const auto written = send(socketHandle, request.data() + sent, request.size() - sent, 0);
            if (written < 0) return false;
            bytesWritten = static_cast<int32_t>(written);
        }
        if (result != NSSL_ERROR_OK || bytesWritten <= 0) return false;
        sent += static_cast<size_t>(bytesWritten);
    }
    return true;
}

bool fetchUrls(std::string &body) {
    const char *configuredHost = klink_discovery_host();
    const char *configuredScheme = klink_discovery_scheme();
    if (configuredHost == nullptr || configuredScheme == nullptr) return false;

    std::string authority(configuredHost);
    const bool useTls = std::string(configuredScheme) != "http";
    uint16_t port = useTls ? 443 : 80;
    std::string route = "/urls";
    const auto routeStart = authority.find('/');
    if (routeStart != std::string::npos) {
        route = authority.substr(routeStart);
        authority.resize(routeStart);
        if (route.back() != '/') route.push_back('/');
        route += "urls";
    }

    std::string host = authority;
    const auto colon = authority.rfind(':');
    if (colon != std::string::npos && authority.find(']') == std::string::npos) {
        char *parseEnd = nullptr;
        const auto configuredPort = std::strtoul(authority.c_str() + colon + 1, &parseEnd, 10);
        if (parseEnd != authority.c_str() + authority.size() || configuredPort == 0 || configuredPort > 65535) return false;
        port = static_cast<uint16_t>(configuredPort);
        host = authority.substr(0, colon);
    }
    if (host.empty()) return false;

    const auto socketHandle = connectSocket(host, port);
    if (socketHandle < 0) return false;

    NSSLContextHandle context = -1;
    NSSLConnectionHandle sslConnection = -1;
    if (useTls) {
        if (!nsslInitialized && NSSLInit() == NSSL_ERROR_OK) {
            nsslInitialized = true;
        }
        if (!nsslInitialized) {
            close(socketHandle);
            return false;
        }
        context = NSSLCreateContext(0);
        if (context < 0 || !addBundleCertificates(context)) {
            if (context >= 0) NSSLDestroyContext(context);
            close(socketHandle);
            return false;
        }
        sslConnection = NSSLCreateConnection(context, host.c_str(), static_cast<int32_t>(host.size()), 0,
                                             socketHandle, 1);
        if (sslConnection < 0) {
            NSSLDestroyContext(context);
            close(socketHandle);
            return false;
        }
    }

    const char *cachedEtag = klink_kiscovery_etag();
    std::string request = "GET " + route + " HTTP/1.1\r\nHost: " + authority +
        "\r\nAccept: application/xml\r\n"
        "User-Agent: Klink/" KLINK_PLUGIN_VERSION "\r\n";
    if (cachedEtag != nullptr && cachedEtag[0] != '\0') {
        request += "If-None-Match: ";
        request += cachedEtag;
        request += "\r\n";
    }
    request += "Connection: close\r\n\r\n";
    std::string response;
    const bool requestSucceeded = sendRequest(socketHandle, sslConnection, request) &&
        readResponse(socketHandle, sslConnection, response);
    if (sslConnection >= 0) NSSLDestroyConnection(sslConnection);
    else close(socketHandle);
    if (context >= 0) NSSLDestroyContext(context);
    if (!requestSucceeded) return false;
    body = std::move(response);
    return true;
}
}

bool klink_fetch_urls() {
    urlsResponse.clear();
    return fetchUrls(urlsResponse);
}

const char *klink_urls_response() {
    return urlsResponse.c_str();
}

const char *klink_load_persisted_urls() {
    uint32_t size = 0;
    const auto sizeStatus = WUPSStorageAPI_GetItemSize(nullptr, PersistedCacheKey,
                                                       WUPS_STORAGE_ITEM_STRING, &size);
    if (sizeStatus == WUPS_STORAGE_ERROR_NOT_FOUND) return nullptr;
    if (sizeStatus != WUPS_STORAGE_ERROR_SUCCESS) {
        std::fprintf(stderr, "Klink: could not read Kiscovery cache size: %s\n",
                     WUPSStorageAPI_GetStatusStr(sizeStatus));
        return nullptr;
    }
    if (size == 0 || size > MaxPersistedCacheBytes) {
        std::fprintf(stderr, "Klink: stored Kiscovery cache has an invalid size\n");
        return nullptr;
    }

    std::vector<char> buffer(static_cast<size_t>(size) + 1, '\0');
    uint32_t bytesRead = 0;
    const auto readStatus = WUPSStorageAPI_GetString(nullptr, PersistedCacheKey,
                                                     buffer.data(), size + 1, &bytesRead);
    if (readStatus != WUPS_STORAGE_ERROR_SUCCESS || bytesRead != size) {
        std::fprintf(stderr, "Klink: could not read Kiscovery cache: %s\n",
                     WUPSStorageAPI_GetStatusStr(readStatus));
        return nullptr;
    }
    persistedUrls.assign(buffer.data(), bytesRead);
    return persistedUrls.c_str();
}

bool klink_store_persisted_urls(const char *etag, const char *xml) {
    if (etag == nullptr || xml == nullptr) return false;
    std::string serialized(etag);
    serialized.push_back('\n');
    serialized += xml;
    if (serialized.size() > MaxPersistedCacheBytes) {
        std::fprintf(stderr, "Klink: Kiscovery cache exceeds persistent storage limit\n");
        return false;
    }

    const auto storeStatus = WUPSStorageAPI_StoreString(nullptr, PersistedCacheKey,
                                                        serialized.c_str());
    if (storeStatus != WUPS_STORAGE_ERROR_SUCCESS) {
        std::fprintf(stderr, "Klink: could not store Kiscovery cache: %s\n",
                     WUPSStorageAPI_GetStatusStr(storeStatus));
        return false;
    }
    const auto saveStatus = WUPSStorageAPI_SaveStorage(false);
    if (saveStatus != WUPS_STORAGE_ERROR_SUCCESS) {
        std::fprintf(stderr, "Klink: could not save Kiscovery cache: %s\n",
                     WUPSStorageAPI_GetStatusStr(saveStatus));
        return false;
    }
    return true;
}
