#include "config.hpp"

namespace {
bool relaunchRequired = false;
std::vector<ConfigItemMultipleValuesPair> networkOptions;

void noticeChanged(ConfigItemBoolean *, bool value) {
    klink_set_startup_notice(value);
    WUPSStorageAPI_StoreBool(nullptr, "startup_notice", value);
}

void networkChanged(ConfigItemMultipleValues *, uint32_t index) {
    const auto *slug = klink_network_slug(index);
    if (slug == nullptr) return;
    if (index != klink_network_selected_index()) relaunchRequired = true;
    klink_set_selected_network(slug);
    if (WUPSStorageAPI_StoreString(nullptr, "connected_network", slug) != WUPS_STORAGE_ERROR_SUCCESS) {
        std::fprintf(stderr, "Klink: could not store selected Kiscovery network\n");
    }
}

namespace boss {
struct Task {
    uint32_t persistentId;
    uint32_t reserved1;
    char name[8];
    uint64_t titleId;
    uint32_t reserved2;
    uint32_t reserved3;
};
static_assert(sizeof(Task) == 32);
}
}

WUPSConfigAPICallbackStatus openConfig(WUPSConfigCategoryHandle root) {
    const bool fetched = klink_fetch_kiscovery();
    WUPSConfigCategoryHandle network{};
    if (WUPSConfigAPI_Category_Create({"Network"}, &network) != WUPSCONFIG_API_RESULT_SUCCESS) return WUPSCONFIG_API_CALLBACK_RESULT_ERROR;
    if (klink_network_count() > 0) {
        const auto count = klink_network_count();
        const auto selected = klink_network_selected_index();
        if (selected == UINT32_MAX) {
            const auto *slug = klink_network_slug(0);
            klink_set_selected_network(slug);
            if (WUPSStorageAPI_StoreString(nullptr, "connected_network", slug) != WUPS_STORAGE_ERROR_SUCCESS) {
                std::fprintf(stderr, "Klink: could not store selected Kiscovery network\n");
            }
            relaunchRequired = true;
        }
        networkOptions.clear();
        networkOptions.reserve(count);
        for (uint32_t index = 0; index < count; ++index) {
            networkOptions.push_back({index, klink_network_name(index)});
        }
        if (WUPSConfigItemMultipleValues_AddToCategory(network, "connected_network", "Connected to",
                selected == UINT32_MAX ? 0 : static_cast<int>(selected),
                selected == UINT32_MAX ? 0 : static_cast<int>(selected),
                networkOptions.data(), static_cast<int>(networkOptions.size()), networkChanged) != WUPSCONFIG_API_RESULT_SUCCESS) {
            return WUPSCONFIG_API_CALLBACK_RESULT_ERROR;
        }
        if (!fetched) {
            if (WUPSConfigItemStub_AddToCategory(network, "Kiscovery unavailable; using cached network list") != WUPSCONFIG_API_RESULT_SUCCESS) {
                return WUPSCONFIG_API_CALLBACK_RESULT_ERROR;
            }
        }
    } else {
        const auto *error = klink_network_error();
        char status[128]{};
        std::snprintf(status, sizeof(status), "Connected to: %s", fetched ? "No networks configured" :
                      (error != nullptr && error[0] != '\0' ? error : "Kiscovery unavailable"));
        if (WUPSConfigItemStub_AddToCategory(network, status) != WUPSCONFIG_API_RESULT_SUCCESS) {
            return WUPSCONFIG_API_CALLBACK_RESULT_ERROR;
        }
    }
    char portText[96]{};
    std::snprintf(portText, sizeof(portText), "Multiplayer UDP port: %u", klink_multiplayer_port());
    if (WUPSConfigItemStub_AddToCategory(network, portText) != WUPSCONFIG_API_RESULT_SUCCESS ||
        WUPSConfigAPI_Category_AddCategory(root, network) != WUPSCONFIG_API_RESULT_SUCCESS) return WUPSCONFIG_API_CALLBACK_RESULT_ERROR;

    WUPSConfigCategoryHandle other{};
    if (WUPSConfigAPI_Category_Create({"Other"}, &other) != WUPSCONFIG_API_RESULT_SUCCESS) return WUPSCONFIG_API_CALLBACK_RESULT_ERROR;
    if (WUPSConfigItemBoolean_AddToCategoryEx(other, "startup_notice", "Show startup notification", true,
                                               klink_startup_notice_enabled(), noticeChanged, "Yes", "No") != WUPSCONFIG_API_RESULT_SUCCESS ||
        WUPSConfigAPI_Category_AddCategory(root, other) != WUPSCONFIG_API_RESULT_SUCCESS) return WUPSCONFIG_API_CALLBACK_RESULT_ERROR;
    return WUPSCONFIG_API_CALLBACK_RESULT_SUCCESS;
}

void closeConfig() {
    WUPSStorageAPI_SaveStorage(false);
    if (relaunchRequired) {
        relaunchRequired = false;
        OSForceFullRelaunch();
        SYSLaunchMenu();
    }
}

void loadSettings() {
    bool value = true;
    if (WUPSStorageAPI_GetBool(nullptr, "startup_notice", &value) != WUPS_STORAGE_ERROR_SUCCESS) {
        value = true;
        WUPSStorageAPI_StoreBool(nullptr, "startup_notice", value);
    }
    klink_set_startup_notice(value);
    char networkSlug[128]{};
    uint32_t networkSlugSize = 0;
    const bool hasStoredNetwork =
        WUPSStorageAPI_GetString(nullptr, "connected_network", networkSlug,
                                 sizeof(networkSlug), &networkSlugSize) == WUPS_STORAGE_ERROR_SUCCESS;
    if (hasStoredNetwork) {
        networkSlug[networkSlugSize < sizeof(networkSlug) ? networkSlugSize : sizeof(networkSlug) - 1] = '\0';
        klink_set_selected_network(networkSlug);
    }
    klink_fetch_kiscovery();
    if (klink_network_selected_index() != UINT32_MAX) {
        const auto *slug = klink_network_slug(klink_network_selected_index());
        if (!hasStoredNetwork || std::strcmp(networkSlug, slug) != 0) {
            if (WUPSStorageAPI_StoreString(nullptr, "connected_network", slug) != WUPS_STORAGE_ERROR_SUCCESS) {
                std::fprintf(stderr, "Klink: could not store selected Kiscovery network\n");
            }
        }
    }
    WUPSStorageAPI_SaveStorage(false);
}

void dynloadEvent(OSDynLoad_Module, void *, OSDynLoad_NotifyReason reason, OSDynLoad_NotifyData *info) {
    if (info != nullptr) klink_rpl_event(info->name, info->dataAddr, info->dataSize, static_cast<int>(reason));
}
