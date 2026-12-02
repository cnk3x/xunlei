# Stage 0 only provides the C/C++ runtime libraries and CA certificates
# copied into the busybox final image (see the `find ... /rootfs/lib`
# below). The launcher bind-mounts the final image's /lib into the
# chroot (cmd/xlp/main.go: vms.Binds("/lib", ...)), so these libraries
# are what the Xunlei kernel actually loads.
#
# Xunlei 3.23.8 requires GLIBCXX_3.4.30, but ubuntu:focal ships GCC 9 /
# libstdc++6 9.4.0, which only provides up to GLIBCXX_3.4.28. The new
# kernel then fails to start ("version `GLIBCXX_3.4.30' not found") and
# the launcher rolls back to 3.23.5.
#
# debian:13-slim ships GCC 14 / libstdc++6 14.2.0, providing up to
# GLIBCXX_3.4.33, which covers 3.23.8 while remaining backward
# compatible with 3.23.5 (GLIBCXX_3.4.19). Installing libstdc++6 and
# libgcc-s1 explicitly (instead of relying on them being pulled in as
# transitive dependencies) keeps the two runtime libraries version
# matched by apt. The `find` below stays architecture-agnostic:
# buildx pulls the matching debian:13-slim variant per TARGETARCH and
# the libraries live under /usr/lib/<triplet>/, which is never
# hardcoded here, so linux/amd64 and linux/arm64 keep working.
FROM --platform=${TARGETARCH} debian:13-slim
ARG TARGETARCH
ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update \
  && apt-get install --no-install-recommends -y ca-certificates tzdata libstdc++6 libgcc-s1 \
  && rm -rf /var/lib/apt/lists/* \
  && mkdir -p /rootfs/etc/ssl/certs /rootfs/lib \
  && find /usr/lib \( -name libdl.so.2 -o -name libgcc_s.so.1 -o -name libstdc++.so.6 \) -exec cp -Lr {} /rootfs/lib/ \; \
  && test -f /rootfs/lib/libstdc++.so.6 \
  && grep -a -q GLIBCXX_3.4.30 /rootfs/lib/libstdc++.so.6 \
  && cp -Lr /usr/share/zoneinfo/Asia/Chongqing /rootfs/etc/localtime \
  && echo "Asia/Chongqing" >/rootfs/etc/timezone \
  && cp -Lr --parents /etc/ssl/certs/ca-certificates.crt /rootfs/

COPY artifacts/xlp-${TARGETARCH} /rootfs/xlp
RUN chmod +x /rootfs/xlp

FROM --platform=${TARGETARCH} busybox:1.37
ARG TARGETARCH

LABEL org.opencontainers.image.authors=cnk3x \
  org.opencontainers.image.source=https://github.com/cnk3x/xunlei \
  org.opencontainers.image.description="迅雷远程下载服务(非官方)" \
  org.opencontainers.image.licenses=MIT

COPY --from=0 /rootfs /

ENV \
  XL_DASHBOARD_PORT=2345 \
  XL_DASHBOARD_IP= \
  XL_DASHBOARD_USERNAME= \
  XL_DIR_DOWNLOAD=/xunlei/downloads \
  XL_PREVENT_UPDATE= \
  XL_UID= \
  XL_GID= \
  XL_DEBUG= \
  XL_SPK_URL=

VOLUME [ "/xunlei/data", "/xunlei/var/packages/pan-xunlei-com" ]
EXPOSE 2345

CMD [ "/xlp" ]
