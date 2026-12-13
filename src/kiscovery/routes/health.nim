import prologue
import route_utils
import sxml

proc health*(ctx: Context) {.async.} =
  logRequest(ctx, 200)
  ctx.response.setHeader("Content-Type", ApiContentType)
  ctx.response.setHeader("Cache-Control", "no-store")
  let response = renderResponse("health", [("ok", "1")])
  ctx.response.setHeader("X-Content-Hash", response.hash)
  resp response.body
