var
  enabled* = true
  startupNotice* = true
  caHandles*: array[3, uint32]
  caHandleActive*: array[3, bool]
  modpackRead* = false
  modpackDlcId* = -1'i64
