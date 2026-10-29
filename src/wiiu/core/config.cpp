#include "config.hpp"

namespace {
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
