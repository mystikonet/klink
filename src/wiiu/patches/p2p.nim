import ../core/runtime
import ../core/state

proc patchP2p*() =
  if not enabled: return
  let currentTitle = titleId()
  let version = titleVersion()
  let port = multiplayerPort()
  var textBase, dataBase: uint32

  if currentTitle in [0x000500001010EC00'u64, 0x000500001010ED00'u64, 0x000500001010EB00'u64]:
    if version != 81 or not findRpl("Turbo.rpx", addr textBase, addr dataBase): return
    discard patchValue[uint16](rplAddress(textBase, dataBase, 0x101A9A52'u32), 0xC000'u16, port)
    discard patchValue[uint16](rplAddress(textBase, dataBase, 0x101A9A54'u32), 0xFFFF'u16, port)
  elif currentTitle in [0x0005000010176900'u64, 0x0005000010176A00'u64, 0x0005000010162B00'u64]:
    if version != 288 or not findRpl("Gambit.rpx", addr textBase, addr dataBase): return
    discard patchValue[uint16](rplAddress(textBase, dataBase, 0x101E8952'u32), 0xC000'u16, port)
    discard patchValue[uint16](rplAddress(textBase, dataBase, 0x101E8954'u32), 0xFFFF'u16, port)
  elif currentTitle in [0x00050000101D7500'u64, 0x00050000101D9D00'u64, 0x00050000101DBE00'u64]:
    if version != 688 or not findRpl("Minecraft.Client.rpx", addr textBase, addr dataBase): return
    let first = rplAddress(textBase, dataBase, 0x03579530'u32)
    let second = rplAddress(textBase, dataBase, 0x0357953C'u32)
    discard patchValue[uint32](first, 0x3C600001'u32, 0x3C600000'u32, true)
    discard patchValue[uint32](first + 4, 0x3863C000'u32, 0x60630000'u32 or uint32(port), true)
    discard patchValue[uint32](second, 0x3C600001'u32, 0x3C600000'u32, true)
    discard patchValue[uint32](second + 4, 0x3863FFFF'u32, 0x60630000'u32 or uint32(port), true)
