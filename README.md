# klink patcher

## Build

The Docker builder includes Nim 2.2.12, devkitPPC, wut, and a piece of shit. Sorry i meant WUPS.

This generates PowerPC C from the Nim plugin module and produces `klink.wps`.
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