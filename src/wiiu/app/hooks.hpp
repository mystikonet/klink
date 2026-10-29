#pragma once

#include "../core/klink_common.hpp"

extern "C" const char *klink_rewrite_hostname(const char *hostname);
extern "C" void klink_file_opened(int target, const char *path, uint32_t handle);
extern "C" bool klink_file_read(int target, uint32_t handle, uint8_t *buffer, uint32_t capacity);
extern "C" void klink_file_closed(int target, uint32_t handle);
extern "C" void klink_rpl_event(const char *path, uint32_t dataAddress, uint32_t dataSize, int reason);
extern "C" uint16_t klink_multiplayer_port(void);
