import std/[net, os, strutils, tables]
import sxml

type ServerConfig* = object
  address*: string
  port*: Port
  urlHosts*: seq[SxmlListItem]

type UrlSetting = tuple[id: int, name: string]

const LegacyUrlSettingPrefix = "DISCOVERY_URL_"

const UrlSettings: array[27, UrlSetting] = [
  (id: 1, name: "NINTENDO_NET_ALLOWLIST_SUFFIX"),
  (id: 2, name: "ACCOUNT_SERVER_API_HOST_PATTERN"),
  (id: 3, name: "CAS_CATALOGING_SOAP_C_SHOP"),
  (id: 4, name: "MIIVERSE_DISCOVERY"),
  (id: 5, name: "ECS_ECOMMERCE_SOAP_C_SHOP"),
  (id: 6, name: "ECS_ECOMMERCE_SOAP_WUP_SHOP"),
  (id: 7, name: "ACCOUNT_SERVER_ALLOWLIST"),
  (id: 8, name: "IDBE_ICON_DATA_CTR"),
  (id: 9, name: "IDBE_ICON_DATA_WUP"),
  (id: 10, name: "IAS_IDENTITY_AUTHENTICATION_SOAP_C_SHOP"),
  (id: 11, name: "HPP_NEX_HTTP_SERVER"),
  (id: 12, name: "SAMURAI_ESHOP_ALLOWLIST"),
  (id: 13, name: "NAT_CHECK_SERVER_PRIMARY"),
  (id: 14, name: "NAT_CHECK_SERVER_SECONDARY"),
  (id: 15, name: "NPNS_DEV_SPOTPASS"),
  (id: 16, name: "BOSS_NPPL_POLICY_LIST"),
  (id: 17, name: "BOSS_NPVK_DEV_REPORTS"),
  (id: 18, name: "BOSS_NPVK_REPORTS"),
  (id: 19, name: "BOSS_NPTS_TASKSHEET"),
  (id: 20, name: "NUS_NET_UPDATE_SOAP_C_SHOP"),
  (id: 21, name: "NUS_NET_UPDATE_SOAP_WUP_SHOP"),
  (id: 22, name: "PLS_UPLOAD"),
  (id: 23, name: "PUSHMO_ESHOP_SERVER"),
  (id: 24, name: "PUSHMORE_ESHOP_SERVER"),
  (id: 25, name: "ACCOUNT_SERVER_SACCOUNT_HOST"),
  (id: 26, name: "NINJA_ESHOP_API"),
  (id: 27, name: "TAGAYA_TITLE_VERSION_LIST")
]

proc readDotEnv(path: string): Table[string, string] =
  result = initTable[string, string]()
  if not fileExists(path):
    return

  var lineNumber = 0
  for line in readFile(path).splitLines():
    inc lineNumber
    let entry = line.strip()
    if entry.len == 0 or entry[0] == '#':
      continue

    let separator = entry.find('=')
    if separator <= 0:
      quit(path & ":" & $lineNumber & ": expected KEY=VALUE", 1)

    let name = entry[0 ..< separator].strip()
    if name.len == 0:
      quit(path & ":" & $lineNumber & ": setting name must not be empty", 1)

    let value = if separator + 1 < entry.len:
      entry[separator + 1 .. ^1].strip()
    else:
      ""
    result[name] = value

proc setting(name: string, dotenv: Table[string, string]): string =
  if existsEnv(name):
    return getEnv(name)
  dotenv[name]

proc hasSetting(name: string, dotenv: Table[string, string]): bool =
  existsEnv(name) or dotenv.hasKey(name)

proc loadServerConfig*(): ServerConfig =
  var dotenv = readDotEnv(getCurrentDir() / ".env")
  result.address = setting("DISCOVERY_HOST", dotenv)
  result.port = Port(parseInt(setting("DISCOVERY_PORT", dotenv)))

  let configuredNetworks = setting("DISCOVERY_NETWORKS", dotenv).split(',')
  for index, configuredSlug in configuredNetworks:
    let networkSlug = configuredSlug.strip().toLowerAscii()
    let networkName = setting(
      "DISCOVERY_NETWORK_" & networkSlug.toUpperAscii() & "_NAME", # this is SO SHIT but idk how else to fucking do it
      dotenv
    )
    for setting in UrlSettings:
      var key = networkSlug.toUpperAscii() & "_" & setting.name
      if not hasSetting(key, dotenv):
        key = LegacyUrlSettingPrefix & networkSlug.toUpperAscii() & "_" & setting.name
      if not hasSetting(key, dotenv) and index == 0:
        key = LegacyUrlSettingPrefix & setting.name

      if hasSetting(key, dotenv):
        result.urlHosts.add((
          id: setting.id,
          name: setting.name.toLowerAscii(),
          network: networkSlug,
          networkName: networkName,
          value: setting(key, dotenv)
        ))
