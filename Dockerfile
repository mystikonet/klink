FROM nimlang/nim:2.2.12 AS nim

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
CMD ["sh", "-c", "make -f Makefile -j$(nproc) && chown -R $(stat -c '%u:%g' /app) /app/build || true"]