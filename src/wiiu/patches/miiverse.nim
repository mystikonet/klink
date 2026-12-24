import std/strutils
import ../core/runtime

const DiscoveryHost* {.strdefine.} = ""
const DiscoveryScheme* {.strdefine.} = "https"

static:
  doAssert DiscoveryHost.len > 0, "Set DiscoveryHost when compiling the plugin"

proc patchOlvRegion*(base, size: uint32): bool =
  let host = networkSetting(4'u32)
  if host == nil: return false
  replaceString(base, size, "discovery.olv.nintendo.net/v1/endpoint", $host & "/v1/endpoint")

proc patchLoadedOlv*() =
  if not olvLoaded(): return
  var base, size: uint32
  if mem2Bounds(addr base, addr size): discard patchOlvRegion(base, size)

proc patchMiiverseMemory*() =
  patchLoadedOlv()
  let oldEntry = makeAllowlist("https", ".nintendo.net", [1'u8, 1, 1, 1, 1])
  let suffix = networkSetting(1'u32)
  if suffix != nil:
    var domain = $suffix
    if domain.startsWith("*."): domain = domain[1 .. ^1]
    let newEntry = makeAllowlist("https", domain, [1'u8, 1, 1, 1, 1])
    discard replaceFirst(0x10000000'u32, 0x10000000'u32, oldEntry, newEntry)
