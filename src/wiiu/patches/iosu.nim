import std/strutils
import ../core/runtime

const IosuPatches = [
  (0xE2282550'u32, 24, "http://", "/pushmore/r/%s"),
  (0xE229A0A0'u32, 15, "http://", "/bst.dat"),
  (0xE229A0D0'u32, 15, "http://", "/bst2.dat"),
  (0xE2281964'u32, 27, "https://", "/tagaya/versionlist/%s/%s/%s"),
  (0xE22819B4'u32, 27, "https://", "/tagaya/versionlist/%s/%s/latest_version"),
  (0xE2282584'u32, 23, "http://", "/pushmo/d/%s/%u"),
  (0xE22825B8'u32, 23, "http://", "/pushmo/c/%u/%u"),
  (0xE2282DB4'u32, 6, "https://", "/ecs/services/ECommerceSOAP"),
  (0xE22830A0'u32, 6, "https://", "/ecs/services/ECommerceSOAP"),
  (0xE22830E0'u32, 21, "https://", "/nus/services/NetUpdateSOAP"),
  (0xE2299990'u32, 16, "", ""),
  (0xE229A600'u32, 22, "https://", "/pls/upload"),
  (0xE229A6AC'u32, 17, "https://", "/reports"),
  (0xE229A6D8'u32, 18, "https://", "/reports"),
  (0xE229B1F4'u32, 19, "https://", "/p01/tasksheet/%s/%s/%s/%s?c=%s&l=%s"),
  (0xE229B238'u32, 19, "https://", "/p01/tasksheet/%s/%s/%s?c=%s&l=%s"),
  (0xE22AB2D8'u32, 9, "https://", "/icondata/%02X/%016llX.idbe"),
  (0xE22AB318'u32, 8, "https://", "/icondata/%02X/%016llX.idbe"),
  (0xE22AB358'u32, 9, "https://", "/icondata/%02X/%016llX-%d.idbe"),
  (0xE22AB398'u32, 8, "https://", "/icondata/%02X/%016llX-%d.idbe"),
  (0xE22B3EF8'u32, 5, "https://", ""),
  (0xE22B3F30'u32, 5, "https://", "/ecs/services/ECommerceSOAP"),
  (0xE22B3F70'u32, 10, "https://", "/ias/services/IdentityAuthenticationSOAP"),
  (0xE22B3FBC'u32, 3, "https://", "/cas/services/CatalogingSOAP"),
  (0xE22B3FFC'u32, 20, "https://", "/nus/services/NetUpdateSOAP"),
  (0xE229DE0C'u32, 11, "", ""),
  (0xE24B8A24'u32, 16, "https://", "/p01/policylist/1/1/UNK"),
  (0xE31930D4'u32, 2, "https://%s%s", "/v%u/api/")
]

proc installIosuPatches*() =
  let sslAddress = if firmwareIs555OrNewer(): 0xE1019F78'u32 else: 0xE1019E84'u32
  discard Mocha_IOSUKernelWrite32(sslAddress, 0xE3A00001'u32)
  for patch in IosuPatches:
    let host = networkSetting(cuint(patch[1]))
    if host == nil: continue
    let domain = if patch[1] == 2 and ($host).startsWith("*"): ($host)[1 .. ^1] else: $host
    let value = patch[2] & domain & patch[3]
    discard Mocha_IOSUMemoryWrite(patch[0], cast[ptr uint8](value.cstring), uint32(value.len + 1))
  discard Mocha_IOSUKernelWrite32(0xE24B3D90'u32, 4)
