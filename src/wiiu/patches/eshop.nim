import ../core/runtime

proc patchEshopMemory*() =
  const base = 0x10000000'u32
  const size = 0x10000000'u32
  let apiHost = networkSetting(26'u32)
  if apiHost != nil:
    discard replaceString(base, size,
      "https://ninja.wup.shop.nintendo.net/ninja/wood_index.html?",
      "http://" & $apiHost & "/ninja/wood_index.html?")
  let oldEntry = makeAllowlist("https", "samurai.wup.shop.nintendo.net", [1'u8, 1, 1, 1, 0])
  let allowlist = networkSetting(12'u32)
  if allowlist != nil:
    let newEntry = makeAllowlist("https", $allowlist, [1'u8, 1, 1, 1, 0])
    discard replaceFirst(base, size, oldEntry, newEntry)
