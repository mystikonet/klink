import std/[os, strutils]

const
  RootCaPath = "vol/content/browser/rootca.pem"
  InitialOmaPath = "vol/content/initial.oma"
  CaBundle = staticRead(currentSourcePath().parentDir / "../../data/ca.pem")

const iosuPatches = [
  (0xE2282550'u32, "http://pushmore.wup.shop.mystiko.ink/pushmore/r/%s"),
  (0xE229A0A0'u32, "http://npns-dev.c.app.mystiko.ink/bst.dat"),
  (0xE229A0D0'u32, "http://npns-dev.c.app.mystiko.ink/bst2.dat"),
  (0xE2281964'u32, "https://tagaya.wup.shop.mystiko.ink/tagaya/versionlist/%s/%s/%s"),
  (0xE22819B4'u32, "https://tagaya.wup.shop.mystiko.ink/tagaya/versionlist/%s/%s/latest_version"),
  (0xE2282584'u32, "http://pushmo.wup.shop.mystiko.ink/pushmo/d/%s/%u"),
  (0xE22825B8'u32, "http://pushmo.wup.shop.mystiko.ink/pushmo/c/%u/%u"),
  (0xE2282DB4'u32, "https://ecs.wup.shop.mystiko.ink/ecs/services/ECommerceSOAP"),
  (0xE22830A0'u32, "https://ecs.wup.shop.mystiko.ink/ecs/services/ECommerceSOAP"),
  (0xE22830E0'u32, "https://nus.wup.shop.mystiko.ink/nus/services/NetUpdateSOAP"),
  (0xE2299990'u32, "nppl.app.mystiko.ink"),
  (0xE229A600'u32, "https://pls.wup.shop.mystiko.ink/pls/upload"),
  (0xE229A6AC'u32, "https://npvk-dev.app.mystiko.ink/reports"),
  (0xE229A6D8'u32, "https://npvk.app.mystiko.ink/reports"),
  (0xE229B1F4'u32, "https://npts.app.mystiko.ink/p01/tasksheet/%s/%s/%s/%s?c=%s&l=%s"),
  (0xE229B238'u32, "https://npts.app.mystiko.ink/p01/tasksheet/%s/%s/%s?c=%s&l=%s"),
  (0xE22AB2D8'u32, "https://idbe-wup.cdn.mystiko.ink/icondata/%02X/%016llX.idbe"),
  (0xE22AB318'u32, "https://idbe-ctr.cdn.mystiko.ink/icondata/%02X/%016llX.idbe"),
  (0xE22AB358'u32, "https://idbe-wup.cdn.mystiko.ink/icondata/%02X/%016llX-%d.idbe"),
  (0xE22AB398'u32, "https://idbe-ctr.cdn.mystiko.ink/icondata/%02X/%016llX-%d.idbe"),
  (0xE22B3EF8'u32, "https://ecs.c.shop.mystiko.ink"),
  (0xE22B3F30'u32, "https://ecs.c.shop.mystiko.ink/ecs/services/ECommerceSOAP"),
  (0xE22B3F70'u32, "https://ias.c.shop.mystiko.ink/ias/services/IdentityAuthenticationSOAP"),
  (0xE22B3FBC'u32, "https://cas.c.shop.mystiko.ink/cas/services/CatalogingSOAP"),
  (0xE22B3FFC'u32, "https://nus.c.shop.mystiko.ink/nus/services/NetUpdateSOAP"),
  (0xE229DE0C'u32, "n.app.mystiko.ink"),
  (0xE24B8A24'u32, "https://nppl.app.mystiko.ink/p01/policylist/1/1/UNK"),
  (0xE31930D4'u32, "https://%s%saccount.mystiko.ink/v%u/api/")
]

proc Mocha_InitLibrary(): cint {.importc, header: "<mocha/mocha.h>".}
proc Mocha_DeInitLibrary(): cint {.importc, header: "<mocha/mocha.h>".}
proc Mocha_IOSUKernelWrite32(address, value: uint32): cint {.importc, header: "<mocha/mocha.h>".}
proc Mocha_IOSUMemoryWrite(address: uint32, buffer: ptr uint8, size: uint32): cint {.importc, header: "<mocha/mocha.h>".}

proc copyMemory(destination: uint32, source: pointer, size: uint32, executable: bool): bool
  {.importc: "klink_copy_memory", cdecl.}
proc mem2Bounds(base, size: ptr uint32): bool {.importc: "klink_mem2_bounds", cdecl.}
proc olvLoaded(): bool {.importc: "klink_olv_loaded", cdecl.}
proc findRpl(name: cstring, textAddress, dataAddress: ptr uint32): bool {.importc: "klink_find_rpl", cdecl.}
proc titleId(): uint64 {.importc: "klink_title_id", cdecl.}
proc titleVersion(): uint16 {.importc: "klink_title_version", cdecl.}
proc firmwareIs555OrNewer(): bool {.importc: "klink_firmware_is_555_or_newer", cdecl.}
proc consoleSerial(output: cstring, capacity: uint32): bool {.importc: "klink_console_serial", cdecl.}
proc showNotice(text: cstring) {.importc: "klink_show_notice", cdecl.}

var
  enabled = true
  startupNotice = true
  caHandles: array[3, uint32]
  caHandleActive: array[3, bool]
  modpackRead = false
  modpackDlcId = -1'i64

proc klinkSetEnabled(value: bool) {.exportc: "klink_set_enabled", cdecl.} =
  enabled = value

proc klinkIsEnabled(): bool {.exportc: "klink_is_enabled", cdecl.} = enabled

proc klinkSetStartupNotice(value: bool) {.exportc: "klink_set_startup_notice", cdecl.} =
  startupNotice = value

proc klinkStartupNoticeEnabled(): bool {.exportc: "klink_startup_notice_enabled", cdecl.} = startupNotice

proc bytesAt(address: uint32): ptr UncheckedArray[uint8] {.inline.} =
  cast[ptr UncheckedArray[uint8]](address)

proc matches(address: uint32, pattern: openArray[uint8]): bool =
  let memory = bytesAt(address)
  for index, value in pattern:
    if memory[index] != value: return false
  true

proc asBytes(value: string, includeTerminator = true): seq[uint8] =
  result = newSeq[uint8](value.len + (if includeTerminator: 1 else: 0))
  if value.len > 0: copyMem(addr result[0], value.cstring, value.len)

proc replaceFirst(startAddress, length: uint32, original, replacement: openArray[uint8]): bool =
  if original.len == 0 or replacement.len > original.len or length < uint32(original.len): return false
  let last = startAddress + length - uint32(original.len)
  var cursor = startAddress
  while cursor <= last:
    if matches(cursor, original):
      return copyMemory(cursor, unsafeAddr replacement[0], uint32(replacement.len), false)
    inc cursor
  false

proc replaceString(startAddress, length: uint32, original, replacement: string): bool =
  let fromBytes = asBytes(original)
  let toBytes = asBytes(replacement)
  replaceFirst(startAddress, length, fromBytes, toBytes)

proc makeAllowlist(scheme, domain: string, flags: openArray[uint8]): seq[uint8] =
  result = newSeq[uint8](16 + 128 + 128 + flags.len)
  if scheme.len > 0: copyMem(addr result[0], scheme.cstring, min(scheme.len, 15))
  if domain.len > 0: copyMem(addr result[16], domain.cstring, min(domain.len, 127))
  for index, value in flags: result[16 + 128 + 128 + index] = value

proc patchOlvRegion(base, size: uint32): bool =
  replaceString(base, size, "discovery.olv.nintendo.net/v1/endpoint", "discovery.olv.mystiko.ink/v1/endpoint")

proc patchLoadedOlv() =
  if not olvLoaded(): return
  var base, size: uint32
  if mem2Bounds(addr base, addr size): discard patchOlvRegion(base, size)

proc patchEshopMemory() =
  const base = 0x10000000'u32
  const size = 0x10000000'u32
  discard replaceString(base, size,
    "https://ninja.wup.shop.nintendo.net/ninja/wood_index.html?",
    "http://samurai.wup.shop.mystiko.ink/ninja/wood_index.html?")
  let oldEntry = makeAllowlist("https", "samurai.wup.shop.nintendo.net", [1'u8, 1, 1, 1, 0])
  let newEntry = makeAllowlist("https", "new.wup.shop.mystiko.ink", [1'u8, 1, 1, 1, 0])
  discard replaceFirst(base, size, oldEntry, newEntry)

proc patchMiiverseMemory() =
  patchLoadedOlv()
  let oldEntry = makeAllowlist("https", ".nintendo.net", [1'u8, 1, 1, 1, 1])
  let newEntry = makeAllowlist("https", ".mystiko.ink", [1'u8, 1, 1, 1, 1])
  discard replaceFirst(0x10000000'u32, 0x10000000'u32, oldEntry, newEntry)

proc isAccountSettings(): bool =
  titleId() in [0x000500101004B000'u64, 0x000500101004B100'u64, 0x000500101004B200'u64]

proc patchAccountMemory() =
  if not isAccountSettings(): return
  const base = 0x10000000'u32
  const size = 0x10000000'u32
  discard replaceString(base, size, "saccount.nintendo.net", "saccount.mystiko.ink")
  let oldEntry = makeAllowlist("https", "account.nintendo.net", [1'u8, 1, 1, 1])
  let newEntry = makeAllowlist("https", "id.mystiko.ink", [1'u8, 1, 1, 1])
  discard replaceFirst(base, size, oldEntry, newEntry)

proc klinkRewriteHostname(hostname: cstring): cstring {.exportc: "klink_rewrite_hostname", cdecl.} =
  if not enabled or hostname == nil: return hostname
  let name = $hostname
  if name == "nncs1.app.nintendowifi.net": return "nncs1.app.mystiko.ink"
  if name == "nncs2.app.nintendowifi.net": return "nncs2.app.mystiko.ink"
  hostname

proc klinkFileOpened(target: cint, path: cstring, handle: uint32)
    {.exportc: "klink_file_opened", cdecl.} =
  if not enabled or path == nil or target < 0 or target > 2: return
  let pathValue = $path
  if pathValue == RootCaPath and (target != 2 or isAccountSettings()):
    caHandles[target] = handle
    caHandleActive[target] = true
  elif pathValue == InitialOmaPath:
    case target
    of 0: patchMiiverseMemory()
    of 1: patchEshopMemory()
    else: discard

proc klinkFileRead(target: cint, handle: uint32, buffer: ptr uint8, capacity: uint32): bool
    {.exportc: "klink_file_read", cdecl.} =
  if not enabled or buffer == nil or target < 0 or target > 2: return false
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
  if not enabled or reason != 1 or path == nil: return
  if ($path).endsWith("nn_olv.rpl"):
    discard patchOlvRegion(dataAddress, dataSize)

proc patchValue[T](address: uint32, expected, replacement: T, executable = false): bool =
  let current = cast[ptr T](address)
  if current[] != expected: return false
  var value = replacement
  copyMemory(address, addr value, uint32(sizeof(T)), executable)

proc rplAddress(textBase, dataBase, virtualAddress: uint32): uint32 =
  if virtualAddress < 0x10000000'u32:
    textBase + virtualAddress - 0x02000000'u32
  else:
    dataBase + virtualAddress - 0x10000000'u32

proc multiplayerPort(): uint16 =
  var serial: array[32, char]
  if not consoleSerial(cast[cstring](addr serial[0]), uint32(serial.len)): return 50000
  var suffix = 0
  for index in 4 .. 7:
    let ch = serial[index]
    suffix *= 10
    if ch >= '0' and ch <= '9': suffix += ord(ch) - ord('0')
  uint16(50000 + suffix)

proc klinkMultiplayerPort(): uint16 {.exportc: "klink_multiplayer_port", cdecl.} = multiplayerPort()

proc patchP2p() =
  if not enabled: return
  let currentTitle = titleId()
  let version = titleVersion()
  let port = multiplayerPort()
  var textBase, dataBase: uint32

  if currentTitle in [0x000500001010EC00'u64, 0x000500001010ED00'u64, 0x000500001010EB00'u64]:
    if version != 81 or not findRpl("Turbo.rpx", addr textBase, addr dataBase): return
    discard patchValue[uint16](rplAddress(textBase, dataBase, 0x101A9A52'u32), 0xC000'u16, port)
    discard patchValue[uint16](rplAddress(textBase, dataBase, 0x101A9A54'u32), 0xFFFF'u16, port)
  elif currentTitle in [0x0005000010176900'u64, 0x0005000010176A00'u64, 0x0005000010162B00'u64]:
    if version != 288 or not findRpl("Gambit.rpx", addr textBase, addr dataBase): return
    discard patchValue[uint16](rplAddress(textBase, dataBase, 0x101E8952'u32), 0xC000'u16, port)
    discard patchValue[uint16](rplAddress(textBase, dataBase, 0x101E8954'u32), 0xFFFF'u16, port)
  elif currentTitle in [0x00050000101D7500'u64, 0x00050000101D9D00'u64, 0x00050000101DBE00'u64]:
    if version != 688 or not findRpl("Minecraft.Client.rpx", addr textBase, addr dataBase): return
    let first = rplAddress(textBase, dataBase, 0x03579530'u32)
    let second = rplAddress(textBase, dataBase, 0x0357953C'u32)
    discard patchValue[uint32](first, 0x3C600001'u32, 0x3C600000'u32, true)
    discard patchValue[uint32](first + 4, 0x3863C000'u32, 0x60630000'u32 or uint32(port), true)
    discard patchValue[uint32](second, 0x3C600001'u32, 0x3C600000'u32, true)
    discard patchValue[uint32](second + 4, 0x3863FFFF'u32, 0x60630000'u32 or uint32(port), true)

proc installIosuPatches() =
  let sslAddress = if firmwareIs555OrNewer(): 0xE1019F78'u32 else: 0xE1019E84'u32
  discard Mocha_IOSUKernelWrite32(sslAddress, 0xE3A00001'u32)
  for patch in iosuPatches:
    discard Mocha_IOSUMemoryWrite(patch[0], cast[ptr uint8](patch[1].cstring), uint32(patch[1].len + 1))
  discard Mocha_IOSUKernelWrite32(0xE24B3D90'u32, 4)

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