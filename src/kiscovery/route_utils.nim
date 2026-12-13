import std/strutils
import prologue

const ApiContentType* = "application/xml; charset=utf-8"

proc logRequest*(ctx: Context, statusCode: int) =
  stderr.writeLine(
    $ctx.request.reqMethod & " " & escape(ctx.request.path) & " " & $statusCode
  )
