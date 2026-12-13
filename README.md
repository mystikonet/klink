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

Build with:

```sh
nim r build.nim
```

For debug builds or clean:

```sh
nim r build.nim --debug
nim r build.nim --verbose-debug
nim r build.nim clean
```

The script requires `DEVKITPRO` and the devkitPPC, WUT, WUMS, WUPS, portlibs, & `elf2rpl`.

If you have previously used the Make method, then it will still work.

### Build the Kiscovery server

The Kiscovery server powers the server behind the plugin.

From the repo root, install its dependencies and build for release:

```sh
nimble install -d
nimble build -d:release kiscovery
```

This creates the `kiscovery` executable in the repository root. Configure your
env vars, then start the server with:

```sh
./kiscovery
```

For a debug build:

```sh
nim r -d:debug kiscovery
```

### Build with Docker

The Docker builder includes Nim, devkitPPC, wut, and WUPS.

```sh
docker build -t klink-builder .
docker run --rm -v "$PWD:/app" klink-builder
```

The container uses the Nim builder by default. To use the Makefile instead:

```sh
docker run --rm -v "$PWD:/app" klink-builder make DEBUG=1 -j"$(nproc)"
docker run --rm -v "$PWD:/app" klink-builder make clean
```