# Klink
<p align="center">
  <img src=".gitlab/assets/35835834-3597345624.png" alt="meowwwww its the klink patcher!!" />
</p>

Klink is a network patcher built from the ground up, to breathe some fresh air into not reusing the same plugin for multiple years.

## Usage

Copy `klink.wps` to your preferred aroma environments plugin folder.

To toggle whether you're connected to Nintendo Network, enter the plugin settings and disable / enable Mystiko Network.

---

## Building

The Docker builder includes Nim 2.2.12, devkitPPC, wut, and WUPS.

> [!NOTE]
> Building with Docker is the reccomended method, building without it is not tested and is very tedious.

This generates PowerPC C from the Nim plugin module and produces `klink.wps` & `klink.elf`.
For a debug build with WUPS logging enabled run `make clean && make DEBUG=1`.

### Build with Docker

```sh
docker build -t klink-builder .
docker run --rm -v "$PWD:/app" klink-builder
```

For a debug build or clean:

```sh
docker run --rm -v "$PWD:/app" klink-builder make DEBUG=1 -j"$(nproc)"
docker run --rm -v "$PWD:/app" klink-builder make clean
```