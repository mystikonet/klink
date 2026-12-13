import std/[httpcore, strutils, times]
import prologue
import route_utils
import sxml

proc matchesIfNoneMatch(headerValues: HttpHeaderValues, etag: string): bool =
  for headerValue in seq[string](headerValues):
    for candidate in headerValue.split(','):
      let tag = candidate.strip()
      if tag == "*" or tag == etag or tag == "W/" & etag:
        return true

proc handler*(hosts: seq[SxmlListItem]): HandlerAsync =
  let response = renderListResponse("urls", "u", hosts)
  let startupTime = int64(epochTime() * 1_000_000_000.0)
  let etag = "\"startup-" & $startupTime & "\""

  result = proc(ctx: Context) {.async.} =
    ctx.response.setHeader("Content-Type", ApiContentType)
    ctx.response.setHeader("Cache-Control", "no-cache")
    ctx.response.setHeader("ETag", etag)
    ctx.response.setHeader("X-Content-Hash", response.hash)

    if matchesIfNoneMatch(
      ctx.request.headers.getOrDefault("If-None-Match"),
      etag
    ):
      logRequest(ctx, 304)
      resp "", Http304
    else:
      logRequest(ctx, 200)
      resp response.body
