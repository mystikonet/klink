#pragma once

#include "klink_common.hpp"

WUPSConfigAPICallbackStatus openConfig(WUPSConfigCategoryHandle root);
void closeConfig();
void loadSettings();
void dynloadEvent(OSDynLoad_Module, void *, OSDynLoad_NotifyReason reason, OSDynLoad_NotifyData *info);
