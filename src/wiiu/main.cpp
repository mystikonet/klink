#include <wups.h>
#include <wups/config_api.h>
#include <wups/config/WUPSConfigItemBoolean.h>
#include <wups/config/WUPSConfigItemStub.h>
#include <wups/storage.h>

#include <coreinit/cache.h>
#include <coreinit/dynload.h>
#include <coreinit/filesystem.h>
#include <coreinit/launch.h>
#include <coreinit/mcp.h>
#include <coreinit/memory.h>
#include <coreinit/memorymap.h>
#include <coreinit/title.h>
#include <kernel/kernel.h>
#include <mocha/mocha.h>
#include <nn/act.h>
#include <netdb.h>
#include <notifications/notifications.h>
#include <sysapp/launch.h>
#include <sysapp/title.h>

#include <cstdio>
#include <cstring>
#include <vector>

extern "C" void NimMain(void);
extern "C" void klink_initialize(void);
extern "C" void klink_deinitialize(void);
extern "C" void klink_application_start(void);
extern "C" void klink_application_ends(void);
extern "C" const char *klink_rewrite_hostname(const char *hostname);
extern "C" void klink_file_opened(int target, const char *path, uint32_t handle);
extern "C" bool klink_file_read(int target, uint32_t handle, uint8_t *buffer, uint32_t capacity);
extern "C" void klink_file_closed(int target, uint32_t handle);
extern "C" void klink_rpl_event(const char *path, uint32_t dataAddress, uint32_t dataSize, int reason);
extern "C" uint16_t klink_multiplayer_port(void);
extern "C" void klink_set_enabled(bool value);
extern "C" bool klink_is_enabled(void);
extern "C" void klink_set_startup_notice(bool value);
extern "C" bool klink_startup_notice_enabled(void);

WUPS_PLUGIN_NAME("Klink");
WUPS_PLUGIN_DESCRIPTION("Mystiko Network patcher");
WUPS_PLUGIN_VERSION("0.2.0");
WUPS_PLUGIN_AUTHOR("Mystiko Team");
WUPS_PLUGIN_LICENSE("PolyForm-Shield-1.0.0");
WUPS_USE_STORAGE("klink");

namespace {
constexpr int kMiiverse = 0;
constexpr int kEshop = 1;
constexpr int kAccount = 2;
bool relaunchRequired = false;

void enabledChanged(ConfigItemBoolean *, bool value) {
    if (value != klink_is_enabled()) relaunchRequired = true;
    klink_set_enabled(value);
    WUPSStorageAPI_StoreBool(nullptr, "enabled", value);
}

void noticeChanged(ConfigItemBoolean *, bool value) {
    klink_set_startup_notice(value);
    WUPSStorageAPI_StoreBool(nullptr, "startup_notice", value);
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

WUPSConfigAPICallbackStatus openConfig(WUPSConfigCategoryHandle root) {
    WUPSConfigCategoryHandle network{};
    if (WUPSConfigAPI_Category_Create({"Network"}, &network) != WUPSCONFIG_API_RESULT_SUCCESS) return WUPSCONFIG_API_CALLBACK_RESULT_ERROR;
    if (WUPSConfigItemBoolean_AddToCategoryEx(network, "enabled", "Connect to Mystiko Network", true,
                                               klink_is_enabled(), enabledChanged, "Yes", "No") != WUPSCONFIG_API_RESULT_SUCCESS) {
        return WUPSCONFIG_API_CALLBACK_RESULT_ERROR;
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
    if (WUPSStorageAPI_GetBool(nullptr, "enabled", &value) != WUPS_STORAGE_ERROR_SUCCESS) {
        value = true;
        WUPSStorageAPI_StoreBool(nullptr, "enabled", value);
    }
    klink_set_enabled(value);
    if (WUPSStorageAPI_GetBool(nullptr, "startup_notice", &value) != WUPS_STORAGE_ERROR_SUCCESS) {
        value = true;
        WUPSStorageAPI_StoreBool(nullptr, "startup_notice", value);
    }
    klink_set_startup_notice(value);
    WUPSStorageAPI_SaveStorage(false);
}

void dynloadEvent(OSDynLoad_Module, void *, OSDynLoad_NotifyReason reason, OSDynLoad_NotifyData *info) {
    if (info != nullptr) klink_rpl_event(info->name, info->dataAddr, info->dataSize, static_cast<int>(reason));
}
}

extern "C" bool klink_copy_memory(uint32_t destination, const void *source, uint32_t size, bool executable) {
    if (destination == 0 || source == nullptr || size == 0) return false;
    KernelCopyData(OSEffectiveToPhysical(destination), OSEffectiveToPhysical(reinterpret_cast<uint32_t>(source)), size);
    DCFlushRange(reinterpret_cast<void *>(destination), size);
    if (executable) ICInvalidateRange(reinterpret_cast<void *>(destination), size);
    return true;
}

extern "C" bool klink_mem2_bounds(uint32_t *base, uint32_t *size) {
    return base != nullptr && size != nullptr && OSGetMemBound(OS_MEM2, base, size) == 0;
}

extern "C" bool klink_olv_loaded() {
    OSDynLoad_Module module = nullptr;
    if (OSDynLoad_IsModuleLoaded("nn_olv", &module) == OS_DYNLOAD_OK && module != nullptr) return true;
    module = nullptr;
    return OSDynLoad_IsModuleLoaded("nn_olv2", &module) == OS_DYNLOAD_OK && module != nullptr;
}

extern "C" bool klink_find_rpl(const char *wanted, uint32_t *textAddress, uint32_t *dataAddress) {
    if (wanted == nullptr) return false;
    const int count = OSDynLoad_GetNumberOfRPLs();
    if (count <= 0) return false;
    std::vector<OSDynLoad_NotifyData> entries(static_cast<size_t>(count));
    if (!OSDynLoad_GetRPLInfo(0, count, entries.data())) return false;
    for (const auto &entry : entries) {
        if (entry.name != nullptr && std::strstr(entry.name, wanted) != nullptr) {
            if (textAddress != nullptr) *textAddress = entry.textAddr;
            if (dataAddress != nullptr) *dataAddress = entry.dataAddr;
            return true;
        }
    }
    return false;
}

extern "C" uint64_t klink_title_id() { return OSGetTitleID(); }

extern "C" uint16_t klink_title_version() {
    const int handle = MCP_Open();
    if (handle < 0) return 0;
    MCPTitleListType info{};
    const auto result = MCP_GetOwnTitleInfo(handle, &info);
    MCP_Close(handle);
    return result == 0 ? info.titleVersion : 0;
}

extern "C" bool klink_firmware_is_555_or_newer() {
    const int handle = MCP_Open();
    if (handle < 0) return true;
    MCPSystemVersion version{};
    const auto result = MCP_GetSystemVersion(handle, &version);
    MCP_Close(handle);
    return result == 0 && version.major == 5 && version.minor == 5 && version.patch >= 5;
}

extern "C" bool klink_console_serial(char *output, uint32_t capacity) {
    if (output == nullptr || capacity == 0) return false;
    const int handle = MCP_Open();
    if (handle < 0) return false;
    alignas(0x40) MCPSysProdSettings settings{};
    const auto result = MCP_GetSysProdSettings(handle, &settings);
    MCP_Close(handle);
    if (result != 0) return false;
    std::snprintf(output, capacity, "%s", settings.serial_id);
    return true;
}

extern "C" void klink_show_notice(const char *text) {
    if (text != nullptr) NotificationModule_AddInfoNotification(text);
}

DECL_FUNCTION(struct hostent *, klink_gethostbyname, const char *name) {
    return real_klink_gethostbyname(klink_rewrite_hostname(name));
}
WUPS_MUST_REPLACE(klink_gethostbyname, WUPS_LOADER_LIBRARY_NSYSNET, gethostbyname);

DECL_FUNCTION(int, klink_getaddrinfo, const char *node, const char *service, const struct addrinfo *hints, struct addrinfo **result) {
    return real_klink_getaddrinfo(klink_rewrite_hostname(node), service, hints, result);
}
WUPS_MUST_REPLACE(klink_getaddrinfo, WUPS_LOADER_LIBRARY_NSYSNET, getaddrinfo);

#define KLINK_FS_HOOKS(suffix, process, targetId)                                                                                  \
    DECL_FUNCTION(int, klink_open_##suffix, FSClient *client, FSCmdBlock *block, char *path, const char *mode, uint32_t *handle, int error) { \
        const int result = real_klink_open_##suffix(client, block, path, mode, handle, error);                                    \
        if (result >= 0 && handle != nullptr) klink_file_opened(targetId, path, *handle);                                         \
        return result;                                                                                                             \
    }                                                                                                                              \
    WUPS_MUST_REPLACE_FOR_PROCESS(klink_open_##suffix, WUPS_LOADER_LIBRARY_COREINIT, FSOpenFile, process);                        \
    DECL_FUNCTION(FSStatus, klink_read_##suffix, FSClient *client, FSCmdBlock *block, uint8_t *buffer, uint32_t size, uint32_t count, FSFileHandle handle, uint32_t unknown, uint32_t flags) { \
        if (size == 1 && klink_file_read(targetId, handle, buffer, count)) return static_cast<FSStatus>(count);                    \
        return real_klink_read_##suffix(client, block, buffer, size, count, handle, unknown, flags);                              \
    }                                                                                                                              \
    WUPS_MUST_REPLACE_FOR_PROCESS(klink_read_##suffix, WUPS_LOADER_LIBRARY_COREINIT, FSReadFile, process);                        \
    DECL_FUNCTION(FSStatus, klink_close_##suffix, FSClient *client, FSCmdBlock *block, FSFileHandle handle, FSErrorFlag mask) {    \
        klink_file_closed(targetId, handle);                                                                                        \
        return real_klink_close_##suffix(client, block, handle, mask);                                                             \
    }                                                                                                                              \
    WUPS_MUST_REPLACE_FOR_PROCESS(klink_close_##suffix, WUPS_LOADER_LIBRARY_COREINIT, FSCloseFile, process)

KLINK_FS_HOOKS(miiverse, WUPS_FP_TARGET_PROCESS_MIIVERSE, kMiiverse);
KLINK_FS_HOOKS(eshop, WUPS_FP_TARGET_PROCESS_ESHOP, kEshop);
KLINK_FS_HOOKS(account, WUPS_FP_TARGET_PROCESS_GAME, kAccount);

INITIALIZE_PLUGIN() {
    NimMain();
    loadSettings();
    WUPSConfigAPI_Init({"Klink"}, openConfig, closeConfig);
    NotificationModule_InitLibrary();
    OSDynLoad_AddNotifyCallback(dynloadEvent, nullptr);
    klink_initialize();
}

DEINITIALIZE_PLUGIN() {
    klink_deinitialize();
    OSDynLoad_DelNotifyCallback(dynloadEvent, nullptr);
    NotificationModule_DeInitLibrary();
}

ON_APPLICATION_START() { klink_application_start(); }
ON_APPLICATION_ENDS() { klink_application_ends(); }