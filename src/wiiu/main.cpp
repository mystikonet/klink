#include "core/klink_common.hpp"
#include "core/config.hpp"
#include "core/runtime.hpp"
#include "app/hooks.hpp"
#include "core/kiscovery.cpp"
#include "core/config.cpp"
#include "core/runtime.cpp"
#include "app/hooks.cpp"

WUPS_PLUGIN_NAME("Klink");
WUPS_PLUGIN_DESCRIPTION("Mystiko Network patcher");
WUPS_PLUGIN_VERSION(KLINK_PLUGIN_VERSION);
WUPS_PLUGIN_AUTHOR("Mystiko Team");
WUPS_PLUGIN_LICENSE("AGPLv3");
WUPS_USE_STORAGE("klink");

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