#pragma once

#include "klink_common.hpp"

extern "C" bool klink_copy_memory(uint32_t destination, const void *source, uint32_t size, bool executable);
extern "C" bool klink_mem2_bounds(uint32_t *base, uint32_t *size);
extern "C" bool klink_olv_loaded();
extern "C" bool klink_find_rpl(const char *wanted, uint32_t *textAddress, uint32_t *dataAddress);
extern "C" uint64_t klink_title_id();
extern "C" uint16_t klink_title_version();
extern "C" bool klink_firmware_is_555_or_newer();
extern "C" bool klink_console_serial(char *output, uint32_t capacity);
extern "C" void klink_show_notice(const char *text);
