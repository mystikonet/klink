#pragma once

#include <stdint.h>

extern "C" {
bool klink_fetch_urls();
const char *klink_urls_response();
const char *klink_load_persisted_urls();
bool klink_store_persisted_urls(const char *etag, const char *xml);
}
