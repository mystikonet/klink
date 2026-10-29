import ../core/runtime

proc installIosuPatches*() =
  let sslAddress = if firmwareIs555OrNewer(): 0xE1019F78'u32 else: 0xE1019E84'u32
  discard Mocha_IOSUKernelWrite32(sslAddress, 0xE3A00001'u32)
  for patch in iosuPatches:
    discard Mocha_IOSUMemoryWrite(patch[0], cast[ptr uint8](patch[1].cstring), uint32(patch[1].len + 1))
  discard Mocha_IOSUKernelWrite32(0xE24B3D90'u32, 4)
