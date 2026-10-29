#include "runtime.hpp"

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
