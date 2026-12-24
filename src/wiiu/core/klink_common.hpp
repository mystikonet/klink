#pragma once

#include <wups.h>
#include <wups/config_api.h>
#include <wups/config/WUPSConfigItemBoolean.h>
#include <wups/config/WUPSConfigItemMultipleValues.h>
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

#define KLINK_PLUGIN_VERSION "1.0.0-rc1"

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
extern "C" void klink_set_startup_notice(bool value);
extern "C" bool klink_startup_notice_enabled(void);
extern "C" const char *klink_discovery_host(void);
extern "C" const char *klink_discovery_scheme(void);
extern "C" const char *klink_ca_bundle(void);
extern "C" uint32_t klink_network_count(void);
extern "C" const char *klink_network_slug(uint32_t index);
extern "C" const char *klink_network_name(uint32_t index);
extern "C" const char *klink_network_selected_name(void);
extern "C" const char *klink_network_error(void);
extern "C" const char *klink_kiscovery_etag(void);
extern "C" uint32_t klink_network_selected_index(void);
extern "C" void klink_set_selected_network(const char *slug);
extern "C" bool klink_fetch_kiscovery(void);

namespace klink {
constexpr int kMiiverse = 0;
constexpr int kEshop = 1;
constexpr int kAccount = 2;
}
