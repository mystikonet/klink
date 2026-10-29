import ../core/runtime

proc patchEshopMemory*() =
  const base = 0x10000000'u32
  const size = 0x10000000'u32
  discard replaceString(base, size,
    "https://ninja.wup.shop.nintendo.net/ninja/wood_index.html?",
    "http://samurai.wup.shop.mystiko.ink/ninja/wood_index.html?")
  let oldEntry = makeAllowlist("https", "samurai.wup.shop.nintendo.net", [1'u8, 1, 1, 1, 0])
  let newEntry = makeAllowlist("https", "new.wup.shop.mystiko.ink", [1'u8, 1, 1, 1, 0])
  discard replaceFirst(base, size, oldEntry, newEntry)
