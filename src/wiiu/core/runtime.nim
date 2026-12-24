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
proc networkSetting*(id: cuint): cstring {.importc: "klink_network_setting", cdecl.}
proc selectedNetworkName*(): cstring {.importc: "klink_network_selected_name", cdecl.}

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
