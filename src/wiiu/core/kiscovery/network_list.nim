import std/[strutils, tables, xmlparser, xmltree]
import pkg/checksums/sha1

type KiscoveryNetwork = object
  slug: string
  name: string
  settings: Table[cuint, string]

var
  networks: seq[KiscoveryNetwork]
  selectedSlug: string
  latestError: string
  cachedEtag: string
  cachedContentHash: string

proc selectedNetworkIndex(): int =
  for index, network in networks:
    if network.slug == selectedSlug:
      return index
  -1

proc parseNetworks(xml, expectedHash: string, contentHash: var string): seq[KiscoveryNetwork] =
  let document = parseXml(xml)
  if document.kind != xnElement or document.tag != "k" or document.attr("op") != "urls":
    raise newException(ValueError, "response is not a Kiscovery URL list")

  let rootHash = document.attr("hash").toUpperAscii()
  if not isValidSha1Hash(rootHash):
    raise newException(ValueError, "Kiscovery url list has no valid SHA-1 hash")
  if expectedHash.len > 0 and
      (not isValidSha1Hash(expectedHash) or rootHash != expectedHash.toUpperAscii()):
    raise newException(ValueError, "Kiscovery hash header does not match the XML hash") # compromised server ?

  let rootEnd = xml.find('>')
  let hashAttributeStart = xml.find(" hash=\"")
  if rootEnd < 0 or hashAttributeStart < 0 or hashAttributeStart >= rootEnd:
    raise newException(ValueError, "Kiscovery URL list has no hash attribute") # same as below comment
  let hashValueStart = hashAttributeStart + " hash=\"".len
  let hashValueEnd = xml.find('"', hashValueStart)
  if hashValueEnd < 0 or hashValueEnd >= rootEnd or
      xml[hashValueStart ..< hashValueEnd].toUpperAscii() != rootHash:
    raise newException(ValueError, "Kiscovery XML hash attribute is malformed") # assume packet damage and drop that shit
                                                                                # (so we don't patch bs)

  let unhashedXml = xml[0 ..< hashAttributeStart] & xml[hashValueEnd + 1 .. ^1]
  if $secureHash(unhashedXml) != rootHash:
    raise newException(ValueError, "Kiscovery XML hash validation failed")
  contentHash = rootHash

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

proc networkCacheHashMatches*(contentHash: string): bool =
  isValidSha1Hash(contentHash) and cachedContentHash.len > 0 and
    cachedContentHash == contentHash.toUpperAscii()

proc setNetworkCacheEtag*(etag: string) =
  cachedEtag = etag

proc loadNetworkList*(xml: string, expectedHash = ""): bool =
  try:
    var contentHash: string
    let updatedNetworks = parseNetworks(xml, expectedHash, contentHash)
    networks = updatedNetworks
    cachedContentHash = contentHash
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
