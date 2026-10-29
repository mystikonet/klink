import ../core/runtime

proc patchOlvRegion*(base, size: uint32): bool =
  replaceString(base, size, "discovery.olv.nintendo.net/v1/endpoint", "discovery.olv.mystiko.ink/v1/endpoint")

proc patchLoadedOlv*() =
  if not olvLoaded(): return
  var base, size: uint32
  if mem2Bounds(addr base, addr size): discard patchOlvRegion(base, size)

proc patchMiiverseMemory*() =
  patchLoadedOlv()
  let oldEntry = makeAllowlist("https", ".nintendo.net", [1'u8, 1, 1, 1, 1])
  let newEntry = makeAllowlist("https", ".mystiko.ink", [1'u8, 1, 1, 1, 1])
  discard replaceFirst(0x10000000'u32, 0x10000000'u32, oldEntry, newEntry)
