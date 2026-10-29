const iosuPatches* = [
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

proc Mocha_InitLibrary*(): cint {.importc, header: "<mocha/mocha.h>".}
proc Mocha_DeInitLibrary*(): cint {.importc, header: "<mocha/mocha.h>".}
proc Mocha_IOSUKernelWrite32*(address, value: uint32): cint {.importc, header: "<mocha/mocha.h>".}
proc Mocha_IOSUMemoryWrite*(address: uint32, buffer: ptr uint8, size: uint32): cint {.importc, header: "<mocha/mocha.h>".}

proc copyMemory*(destination: uint32, source: pointer, size: uint32, executable: bool): bool
  {.importc: "klink_copy_memory", cdecl.}
proc mem2Bounds*(base, size: ptr uint32): bool {.importc: "klink_mem2_bounds", cdecl.}
proc olvLoaded*(): bool {.importc: "klink_olv_loaded", cdecl.}
proc findRpl*(name: cstring, textAddress, dataAddress: ptr uint32): bool {.importc: "klink_find_rpl", cdecl.}
proc titleId*(): uint64 {.importc: "klink_title_id", cdecl.}
proc titleVersion*(): uint16 {.importc: "klink_title_version", cdecl.}
proc firmwareIs555OrNewer*(): bool {.importc: "klink_firmware_is_555_or_newer", cdecl.}
proc consoleSerial*(output: cstring, capacity: uint32): bool {.importc: "klink_console_serial", cdecl.}
proc showNotice*(text: cstring) {.importc: "klink_show_notice", cdecl.}

proc bytesAt*(address: uint32): ptr UncheckedArray[uint8] {.inline.} =
  cast[ptr UncheckedArray[uint8]](address)

proc matches*(address: uint32, pattern: openArray[uint8]): bool =
  let memory = bytesAt(address)
  for index, value in pattern:
    if memory[index] != value: return false
  true

proc asBytes*(value: string, includeTerminator = true): seq[uint8] =
  result = newSeq[uint8](value.len + (if includeTerminator: 1 else: 0))
  if value.len > 0: copyMem(addr result[0], value.cstring, value.len)

proc replaceFirst*(startAddress, length: uint32, original, replacement: openArray[uint8]): bool =
  if original.len == 0 or replacement.len > original.len or length < uint32(original.len): return false
  let last = startAddress + length - uint32(original.len)
  var cursor = startAddress
  while cursor <= last:
    if matches(cursor, original):
      return copyMemory(cursor, unsafeAddr replacement[0], uint32(replacement.len), false)
    inc cursor
  false

proc replaceString*(startAddress, length: uint32, original, replacement: string): bool =
  let fromBytes = asBytes(original)
  let toBytes = asBytes(replacement)
  replaceFirst(startAddress, length, fromBytes, toBytes)

proc makeAllowlist*(scheme, domain: string, flags: openArray[uint8]): seq[uint8] =
  result = newSeq[uint8](16 + 128 + 128 + flags.len)
  if scheme.len > 0: copyMem(addr result[0], scheme.cstring, min(scheme.len, 15))
  if domain.len > 0: copyMem(addr result[16], domain.cstring, min(domain.len, 127))
  for index, value in flags: result[16 + 128 + 128 + index] = value

proc patchValue*[T](address: uint32, expected, replacement: T, executable = false): bool =
  let current = cast[ptr T](address)
  if current[] != expected: return false
  var value = replacement
  copyMemory(address, addr value, uint32(sizeof(T)), executable)

proc rplAddress*(textBase, dataBase, virtualAddress: uint32): uint32 =
  if virtualAddress < 0x10000000'u32:
    textBase + virtualAddress - 0x02000000'u32
  else:
    dataBase + virtualAddress - 0x10000000'u32

proc multiplayerPort*(): uint16 =
  var serial: array[32, char]
  if not consoleSerial(cast[cstring](addr serial[0]), uint32(serial.len)): return 50000
  var suffix = 0
  for index in 4 .. 7:
    let ch = serial[index]
    suffix *= 10
    if ch >= '0' and ch <= '9': suffix += ord(ch) - ord('0')
  uint16(50000 + suffix)
