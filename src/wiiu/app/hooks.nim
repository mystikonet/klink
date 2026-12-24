import std/[strutils]

import ../core/config
import ../core/runtime
import ../core/state
import ../patches/miiverse
import ../patches/eshop
import ../patches/account

proc klinkRewriteHostname(hostname: cstring): cstring {.exportc: "klink_rewrite_hostname", cdecl.} =
  if hostname == nil: return hostname
  let name = $hostname
  if name == "nncs1.app.nintendowifi.net":
    let target = networkSetting(13)
    if target != nil: return target
  if name == "nncs2.app.nintendowifi.net":
    let target = networkSetting(14)
    if target != nil: return target
  hostname

proc klinkFileOpened(target: cint, path: cstring, handle: uint32)
    {.exportc: "klink_file_opened", cdecl.} =
  if path == nil or target < 0 or target > 2: return
  let pathValue = $path
  if pathValue == RootCaPath and (target != 2 or isAccountSettings()):
    if target == 2:
      patchAccountMemory()
    caHandles[target] = handle
    caHandleActive[target] = true
  elif pathValue == InitialOmaPath:
    case target
    of 0: patchMiiverseMemory()
    of 1: patchEshopMemory()
    else: discard

proc klinkFileRead(target: cint, handle: uint32, buffer: ptr uint8, capacity: uint32): bool
    {.exportc: "klink_file_read", cdecl.} =
  if buffer == nil or target < 0 or target > 2: return false
  if not caHandleActive[target] or caHandles[target] != handle: return false
  if capacity <= uint32(CaBundle.len): return false
  copyMem(buffer, CaBundle.cstring, CaBundle.len)
  cast[ptr UncheckedArray[uint8]](buffer)[CaBundle.len] = 0
  true

proc klinkFileClosed(target: cint, handle: uint32)
    {.exportc: "klink_file_closed", cdecl.} =
  if target >= 0 and target <= 2 and caHandleActive[target] and caHandles[target] == handle:
    caHandleActive[target] = false

proc klinkRplEvent(path: cstring, dataAddress, dataSize: uint32, reason: cint)
    {.exportc: "klink_rpl_event", cdecl.} =
  if reason != 1 or path == nil: return
  if ($path).endsWith("nn_olv.rpl"):
    discard patchOlvRegion(dataAddress, dataSize)

proc klinkMultiplayerPort(): uint16 {.exportc: "klink_multiplayer_port", cdecl.} =
  multiplayerPort()

proc klinkDiscoveryHost(): cstring {.exportc: "klink_discovery_host", cdecl.} =
  DiscoveryHost.cstring

proc klinkDiscoveryScheme(): cstring {.exportc: "klink_discovery_scheme", cdecl.} =
  DiscoveryScheme.cstring

proc klinkCaBundle(): cstring {.exportc: "klink_ca_bundle", cdecl.} =
  CaBundle.cstring
