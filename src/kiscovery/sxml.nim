import std/strutils
import pkg/checksums/sha1

type SxmlAttribute* = tuple[name, value: string]
type SxmlListItem* = tuple[id: int, name, network, networkName, value: string]
type SxmlResponse* = tuple[body, hash: string]

proc addHash(xml: string): SxmlResponse =
  # data integ
  result.hash = $secureHash(xml)
  let rootEnd = xml.find('>')
  let attributeEnd = if xml[rootEnd - 1] == '/': rootEnd - 1 else: rootEnd
  result.body = xml[0 ..< attributeEnd] & " hash=\"" & result.hash & "\"" &
    xml[attributeEnd .. ^1]

proc escapeAttribute(value: string): string =
  result = newStringOfCap(value.len)
  for character in value:
    case character
    of '&': result.add("&amp;")
    of '<': result.add("&lt;")
    of '>': result.add("&gt;")
    of '"': result.add("&quot;")
    of '\t': result.add("&#9;")
    of '\n': result.add("&#10;")
    of '\r': result.add("&#13;")
    else:
      if ord(character) < 0x20:
        raise newException(ValueError, "SXML attribute contains an invalid xml char")
      result.add(character)

proc renderResponse*(
  operation: string,
  attributes: openArray[SxmlAttribute]
): SxmlResponse =
  var xml = "<k v=\"1\" op=\"" & escapeAttribute(operation) & "\""
  for attribute in attributes:
    xml.add(' ')
    xml.add(attribute.name)
    xml.add("=\"")
    xml.add(escapeAttribute(attribute.value))
    xml.add('"')
  xml.add("/>")
  result = addHash(xml)

proc renderListResponse*(
  operation: string,
  itemName: string,
  items: openArray[SxmlListItem]
): SxmlResponse =
  var networkCount = 0
  for index, item in items:
    if index == 0 or items[index - 1].network != item.network:
      inc networkCount

  var xml = "<k v=\"1\" op=\"" & escapeAttribute(operation) &
    "\" count=\"" & $items.len & "\" networks=\"" & $networkCount & "\">"

  var index = 0
  while index < items.len:
    let network = items[index].network
    let networkName = items[index].networkName
    var networkEnd = index + 1
    while networkEnd < items.len and items[networkEnd].network == network:
      inc networkEnd

    xml.add("<n s=\"" & escapeAttribute(network) & "\" n=\"" &
      escapeAttribute(networkName) & "\" c=\"" & $(networkEnd - index) & "\">")
    for itemIndex in index ..< networkEnd:
      let item = items[itemIndex]
      xml.add("<" & itemName & " i=\"" & $item.id & "\" n=\"" &
        escapeAttribute(item.name) & "\">")
      xml.add(escapeAttribute(item.value))
      xml.add("</" & itemName & ">")
    xml.add("</n>")
    index = networkEnd

  xml.add("</k>")
  result = addHash(xml)
