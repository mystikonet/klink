#include "hooks.hpp"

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

KLINK_FS_HOOKS(miiverse, WUPS_FP_TARGET_PROCESS_MIIVERSE, klink::kMiiverse);
KLINK_FS_HOOKS(eshop, WUPS_FP_TARGET_PROCESS_ESHOP, klink::kEshop);
KLINK_FS_HOOKS(account, WUPS_FP_TARGET_PROCESS_GAME, klink::kAccount);
