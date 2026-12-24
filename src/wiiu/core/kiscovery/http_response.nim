import std/strutils

type HttpResponse* = object
  statusCode*: int
  etag*: string
  contentHash*: string
  body*: string

proc decodeChunked(body: string): string =
  var cursor = 0
  while cursor < body.len:
    let lineEnd = body.find("\r\n", cursor)
    if lineEnd < 0:
      raise newException(ValueError, "incomplete chunked Kiscovery response")
    let extensionStart = body.find(';', cursor)
    let sizeEnd = if extensionStart >= 0 and extensionStart < lineEnd: extensionStart else: lineEnd
    let chunkSize = parseHexInt(body[cursor ..< sizeEnd].strip())
    cursor = lineEnd + 2
    if chunkSize == 0:
      while true:
        let trailerEnd = body.find("\r\n", cursor)
        if trailerEnd < 0:
          raise newException(ValueError, "incomplete chunked response trailer")
        if trailerEnd == cursor:
          return
        cursor = trailerEnd + 2
    if chunkSize < 0 or chunkSize > body.len - cursor:
      raise newException(ValueError, "invalid chunk size in Kiscovery response")
    result.add(body[cursor ..< cursor + chunkSize])
    cursor += chunkSize
    if body[cursor ..< min(cursor + 2, body.len)] != "\r\n":
      raise newException(ValueError, "invalid chunk terminator in Kiscovery response")
    cursor += 2
  raise newException(ValueError, "Kiscovery chunked response has no final chunk")

proc parseHttpResponse*(response: string): HttpResponse =
  let headerEnd = response.find("\r\n\r\n")
  if headerEnd < 0:
    raise newException(ValueError, "Kiscovery response has no HTTP headers")

  let statusEnd = response.find("\r\n")
  if statusEnd < 0 or headerEnd < statusEnd:
    raise newException(ValueError, "Kiscovery response has no HTTP status")
  let statusParts = response[0 ..< statusEnd].splitWhitespace()
  if statusParts.len < 2:
    raise newException(ValueError, "Kiscovery response has an invalid HTTP status")
  result.statusCode = parseInt(statusParts[1])

  var contentLength = -1
  var isChunked = false
  for line in response[statusEnd + 2 ..< headerEnd].split("\r\n"):
    let separator = line.find(':')
    if separator < 0:
      continue
    let name = line[0 ..< separator].toLowerAscii()
    let value = line[separator + 1 .. ^1].strip()
    if name == "content-length":
      contentLength = parseInt(value)
    elif name == "transfer-encoding":
      isChunked = value.toLowerAscii() == "chunked"
    elif name == "etag":
      result.etag = value
    elif name == "x-content-hash":
      result.contentHash = value

  let bodyStart = headerEnd + 4
  let responseBody = response.substr(bodyStart)
  if isChunked:
    result.body = decodeChunked(responseBody)
    return
  if contentLength >= 0:
    if contentLength > responseBody.len:
      raise newException(ValueError, "incomplete Kiscovery HTTP body")
    if contentLength == 0:
      return
    result.body = responseBody[0 ..< contentLength]
    return
  result.body = responseBody
