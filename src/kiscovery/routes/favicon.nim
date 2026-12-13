import std/os
import prologue
import route_utils

const Favicon = staticRead(currentSourcePath().parentDir / "../resources/favicon.ico")

proc handler*(ctx: Context) {.async.} =
  logRequest(ctx, 200)
  ctx.response.setHeader("Content-Type", "image/x-icon")
  resp Favicon
