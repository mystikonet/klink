import ../core/runtime
import ../core/state
import ../patches/account
import ../patches/iosu
import ../patches/miiverse
import ../patches/p2p

proc klinkSetEnabled(value: bool) {.exportc: "klink_set_enabled", cdecl.} =
  enabled = value

proc klinkIsEnabled(): bool {.exportc: "klink_is_enabled", cdecl.} = enabled

proc klinkSetStartupNotice(value: bool) {.exportc: "klink_set_startup_notice", cdecl.} =
  startupNotice = value

proc klinkStartupNoticeEnabled(): bool {.exportc: "klink_startup_notice_enabled", cdecl.} = startupNotice

proc klinkInitialize*() {.exportc: "klink_initialize", cdecl.} =
  if Mocha_InitLibrary() != 0: return
  if enabled:
    installIosuPatches()
    if startupNotice: showNotice("Using Mystiko")
  elif startupNotice:
    showNotice("Using Nintendo Network")

proc klinkDeinitialize*() {.exportc: "klink_deinitialize", cdecl.} =
  discard Mocha_DeInitLibrary()

proc klinkApplicationStart*() {.exportc: "klink_application_start", cdecl.} =
  modpackRead = false
  modpackDlcId = -1
  if enabled:
    patchLoadedOlv()
    patchP2p()
    patchAccountMemory()

proc klinkApplicationEnds*() {.exportc: "klink_application_ends", cdecl.} =
  discard
