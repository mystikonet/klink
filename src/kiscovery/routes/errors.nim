import prologue
import route_utils
import sxml

proc notFound*(ctx: Context) {.async.} =
  ctx.response.setHeader("Content-Type", ApiContentType)
  if ctx.request.path in ["/", "/health", "/urls"]:
    let status = Http405
    logRequest(ctx, int(status))
    ctx.response.setHeader("Allow", "GET, HEAD")
    let response = renderResponse("error", [("code", $int(status))])
    ctx.response.setHeader("X-Content-Hash", response.hash)
    resp response.body, status
  else:
    let status = Http404
    logRequest(ctx, int(status))
    let response = renderResponse("error", [("code", $int(status))])
    ctx.response.setHeader("X-Content-Hash", response.hash)
    resp response.body, status
