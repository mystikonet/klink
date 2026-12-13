import prologue
import route_utils
import sxml

proc home*(ctx: Context) {.async.} =
  logRequest(ctx, 200)
  ctx.response.setHeader("Content-Type", ApiContentType)
  let response = renderResponse("home", [("ok", "1")])
  ctx.response.setHeader("X-Content-Hash", response.hash)
  resp response.body
