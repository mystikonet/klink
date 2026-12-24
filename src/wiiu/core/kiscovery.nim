import std/strutils
import ./kiscovery/[http_response, network_list]
export network_list

proc fetchUrls(): bool {.importc: "klink_fetch_urls", cdecl.}
proc urlsResponse(): cstring {.importc: "klink_urls_response", cdecl.}
proc loadPersistedUrls(): cstring {.importc: "klink_load_persisted_urls", cdecl.}
proc storePersistedUrls(etag, xml: cstring): bool {.importc: "klink_store_persisted_urls", cdecl.}

proc restoreCachedNetworkList() =
  let serialized = loadPersistedUrls()
  if serialized == nil:
    return

  let cached = $serialized
  let separator = cached.find('\n')
  if separator < 0 or separator == cached.high:
    setNetworkError("Invalid persisted Kiscovery cache")
    return

  let xml = cached[separator + 1 .. ^1]
  if loadNetworkList(xml):
    setNetworkCacheEtag(cached[0 ..< separator])

proc refreshKiscovery*(): bool {.exportc: "klink_fetch_kiscovery", cdecl.} =
  if not hasNetworkCache():
    restoreCachedNetworkList()

  if not fetchUrls():
    setNetworkError("error when fetching /urls")
    return false

  let response = urlsResponse()
  if response == nil:
    setNetworkError("Kiscovery returned an empty response") # should never happen imo
    return false

  try:
    let parsed = parseHttpResponse($response)
    case parsed.statusCode
    of 200:
      if parsed.contentHash.len == 0:
        setNetworkError("Kiscovery isnt returning hash! Hold up. Wait a minute, something aint right.")
        false
      elif loadNetworkList(parsed.body, parsed.contentHash):
        if not storePersistedUrls(parsed.etag.cstring, parsed.body.cstring):
          stderr.writeLine("Klink: could not persist the updated Kiscovery cache")
        setNetworkCacheEtag(parsed.etag)
        true
      else:
        false
    of 304:
      if hasNetworkCache(): # TODO: should we check the hash again even if its 304?
        clearNetworkError()
        true
      else:
        setNetworkError("Kiscovery returned 304 without a cached URL list") # cloudflare error
        false
    else:
      setNetworkError("Kiscovery returned HTTP status " & $parsed.statusCode)
      false
  except ValueError as error:
    setNetworkError("Invalid Kiscovery HTTP response: " & error.msg)
    false
