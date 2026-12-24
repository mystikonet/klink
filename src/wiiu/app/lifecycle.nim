import ../core/runtime
import ../core/state
import ../core/kiscovery
import ../patches/account
import ../patches/iosu
import ../patches/miiverse
import ../patches/p2p

proc klinkSetStartupNotice(value: bool) {.exportc: "klink_set_startup_notice", cdecl.} =
  startupNotice = value

proc klinkStartupNoticeEnabled(): bool {.exportc: "klink_startup_notice_enabled", cdecl.} = startupNotice

proc klinkInitialize*() {.exportc: "klink_initialize", cdecl.} =
  if Mocha_InitLibrary() != 0: return
  installIosuPatches()
  if startupNotice:
    let networkName = selectedNetworkName()
    if networkName != nil:
      showNotice(("Connected to " & $networkName).cstring)
    else:
      showNotice("Kiscovery network unavailable")

proc klinkDeinitialize*() {.exportc: "klink_deinitialize", cdecl.} =
  discard Mocha_DeInitLibrary()

proc klinkApplicationStart*() {.exportc: "klink_application_start", cdecl.} =
  modpackRead = false
  modpackDlcId = -1
  resetAccountMemoryPatch()
  if refreshKiscovery(): installIosuPatches()
  patchLoadedOlv()
  patchP2p()

proc klinkApplicationEnds*() {.exportc: "klink_application_ends", cdecl.} =
  discard
