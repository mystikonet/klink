FROM nimlang/nim:2.4.4 AS nim

FROM ghcr.io/wiiu-env/devkitppc:20260504

COPY --from=nim /opt/nim /opt/nim

COPY --from=ghcr.io/wiiu-env/libnotifications:20240426 /artifacts $DEVKITPRO
COPY --from=ghcr.io/wiiu-env/libfunctionpatcher:20230621 /artifacts $DEVKITPRO
COPY --from=ghcr.io/wiiu-env/libkernel:20230621 /artifacts $DEVKITPRO
COPY --from=ghcr.io/wiiu-env/libmocha:20231127 /artifacts $DEVKITPRO
COPY --from=ghcr.io/wiiu-env/wiiumodulesystem:20250219 /artifacts $DEVKITPRO
COPY --from=ghcr.io/wiiu-env/wiiupluginsystem:20260503 /artifacts $DEVKITPRO

WORKDIR /app
ENV PATH="/opt/nim/bin:${PATH}"
CMD ["sh", "-c", "nim r build.nim && chown -R $(stat -c '%u:%g' /app) /app/build /app/klink.elf /app/klink.wps"]