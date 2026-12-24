import std/[strutils, tables, xmlparser, xmltree]

type KiscoveryNetwork = object
  slug: string
  name: string
  settings: Table[cuint, string]

var
  networks: seq[KiscoveryNetwork]
  selectedSlug: string
  latestError: string
  cachedEtag: string

proc selectedNetworkIndex(): int =
  for index, network in networks:
    if network.slug == selectedSlug:
      return index
  -1

proc parseNetworks(xml: string): seq[KiscoveryNetwork] =
  let document = parseXml(xml)
  if document.kind != xnElement or document.tag != "k" or document.attr("op") != "urls":
    raise newException(ValueError, "response is not a Kiscovery URL list")

  for node in document:
    if node.kind != xnElement or node.tag != "n":
      continue

    var network = KiscoveryNetwork(
      slug: node.attr("s"),
      name: node.attr("n"),
      settings: initTable[cuint, string]()
    )
    if network.slug.len == 0 or network.name.len == 0:
      raise newException(ValueError, "Kiscovery network is missing its slug or name")

    for settingNode in node:
      if settingNode.kind != xnElement or settingNode.tag != "u":
        continue
      let id = parseInt(settingNode.attr("i"))
      if id <= 0 or id > int(high(cint)):
        raise newException(ValueError, "Kiscovery URL setting has an invalid ID")
      let settingId = cuint(id)
      if network.settings.hasKey(settingId):
        raise newException(ValueError, "Kiscovery network contains a duplicate URL setting")
      network.settings[settingId] = settingNode.innerText

    if network.settings.len == 0:
      raise newException(ValueError, "Kiscovery network contains no URL settings")
    result.add(network)

  if result.len == 0:
    raise newException(ValueError, "Kiscovery returned no networks")

proc setNetworkError*(message: string) =
  latestError = message
  stderr.writeLine("Klink: " & latestError)

proc clearNetworkError*() =
  latestError.setLen(0)

proc hasNetworkCache*(): bool =
  networks.len > 0

proc setNetworkCacheEtag*(etag: string) =
  cachedEtag = etag

proc loadNetworkList*(xml: string): bool =
  try:
    networks = parseNetworks(xml)
    if selectedNetworkIndex() < 0:
      selectedSlug = networks[0].slug
    clearNetworkError()
    true
  except XmlError as error:
    setNetworkError("Invalid Kiscovery XML: " & error.msg)
    false
  except ValueError as error:
    setNetworkError("Invalid Kiscovery URL list: " & error.msg)
    false

proc klinkNetworkCount(): cuint {.exportc: "klink_network_count", cdecl.} =
  cuint(networks.len)

proc klinkNetworkSlug(index: cuint): cstring {.exportc: "klink_network_slug", cdecl.} =
  if index >= cuint(networks.len): return nil
  networks[int(index)].slug.cstring

proc klinkNetworkName(index: cuint): cstring {.exportc: "klink_network_name", cdecl.} =
  if index >= cuint(networks.len): return nil
  networks[int(index)].name.cstring

proc klinkSelectedNetworkName(): cstring {.exportc: "klink_network_selected_name", cdecl.} =
  let index = selectedNetworkIndex()
  if index < 0: return nil
  networks[index].name.cstring

proc klinkNetworkError(): cstring {.exportc: "klink_network_error", cdecl.} =
  latestError.cstring

proc klinkKiscoveryEtag(): cstring {.exportc: "klink_kiscovery_etag", cdecl.} =
  cachedEtag.cstring

proc klinkSelectedNetworkIndex(): cuint {.exportc: "klink_network_selected_index", cdecl.} =
  let index = selectedNetworkIndex()
  if index < 0: return high(cuint)
  cuint(index)

proc klinkSetSelectedNetwork(slug: cstring) {.exportc: "klink_set_selected_network", cdecl.} =
  selectedSlug = if slug == nil: "" else: $slug

proc klinkNetworkSetting(id: cuint): cstring {.exportc: "klink_network_setting", cdecl.} =
  let index = selectedNetworkIndex()
  if index < 0 or not networks[index].settings.hasKey(id): return nil
  networks[index].settings[id].cstring
