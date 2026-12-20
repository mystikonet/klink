import ../core/runtime

proc isAccountSettings*(): bool =
  titleId() in [0x000500101004B000'u64, 0x000500101004B100'u64, 0x000500101004B200'u64]

proc patchAccountMemory*() =
  if not isAccountSettings(): return
  const base = 0x10000000'u32
  const size = 0x10000000'u32
  discard replaceString(base, size, "saccount.nintendo.net", "saccount.mystiko.ink")
  let oldEntry = makeAllowlist("https", "account.nintendo.net", [1'u8, 1, 1, 1])
  let newEntry = makeAllowlist("https", "account.mystiko.ink", [1'u8, 1, 1, 1])
  discard replaceFirst(base, size, oldEntry, newEntry)
