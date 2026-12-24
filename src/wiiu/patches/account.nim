import ../core/runtime

var accountMemoryPatchAttempted = false

proc isAccountSettings*(): bool =
  titleId() in [0x000500101004B000'u64, 0x000500101004B100'u64, 0x000500101004B200'u64]

proc resetAccountMemoryPatch*() =
  accountMemoryPatchAttempted = false

proc patchAccountMemory*() =
  if not isAccountSettings() or accountMemoryPatchAttempted: return
  accountMemoryPatchAttempted = true
  const base = 0x10000000'u32
  const size = 0x10000000'u32
  let host = networkSetting(25'u32)
  if host != nil:
    discard replaceString(base, size, "saccount.nintendo.net", $host)
  let oldEntry = makeAllowlist("https", "account.nintendo.net", [1'u8, 1, 1, 1])
  let allowlist = networkSetting(7'u32)
  if allowlist != nil:
    let newEntry = makeAllowlist("https", $allowlist, [1'u8, 1, 1, 1])
    discard replaceFirst(base, size, oldEntry, newEntry)
