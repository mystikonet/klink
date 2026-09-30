proc klinkInitialize*() {.exportc: "klink_initialize", cdecl.} =
  discard

proc klinkDeinitialize*() {.exportc: "klink_deinitialize", cdecl.} =
  discard

proc klinkApplicationStart*() {.exportc: "klink_application_start", cdecl.} =
  discard

proc klinkApplicationEnds*() {.exportc: "klink_application_ends", cdecl.} =
  discard