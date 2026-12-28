ARG RUNTIME=alpine

FROM scratch AS wheels
ADD --checksum=sha256:98269cfc89758ad9fbdd7fadbc4c3dd5616ece28d2503d35ba387f35b74cea72 \
    https://github.com/NEANC/ALAS-Wheels/releases/download/cp312-runtime-1/ALAS-cp312-linux_x86_64.zip /runtime.zip

FROM python:3.12.16-slim-bookworm AS runtime-slim
LABEL org.opencontainers.image.title="ALAS Python 3.12 + uv"

RUN set -eu; \
    export http_proxy="${http_proxy:-${HTTP_PROXY:-}}" \
           https_proxy="${https_proxy:-${HTTPS_PROXY:-${HTTP_PROXY:-}}}" \
           no_proxy="${no_proxy:-${NO_PROXY:-}}"; \
    apt-get update; \
    apt-get install -y --no-install-recommends adb ca-certificates curl git iproute2 libgomp1; \
    rm -rf /var/lib/apt/lists/*

COPY --from=ghcr.io/astral-sh/uv:0.13.13 /uv /usr/local/bin/uv
# 安装时断网，压缩包和解压后的 wheel 都不进入运行镜像。
RUN --network=none --mount=from=wheels,target=/input --mount=type=tmpfs,target=/tmp \
    export VIRTUAL_ENV=/opt/venv UV_PYTHON_DOWNLOADS=never UV_OFFLINE=1 UV_LINK_MODE=copy \
    && python -m zipfile -e /input/runtime.zip /tmp/wheels \
    && uv venv --python /usr/local/bin/python /opt/venv \
    && uv pip sync --no-cache --no-index --find-links /tmp/wheels --only-binary :all: \
        --require-hashes /tmp/wheels/requirements.txt \
    && uv pip check

# PyAV 和自编译的原生库需要 glibc，保留 Debian 的加载器和库目录。
FROM runtime-slim AS glibc
RUN <<'SH'
set -eu
lib=/lib/x86_64-linux-gnu
mkdir -p /runtime/lib64 "/runtime$lib" /runtime/usr/bin
cp -L /usr/bin/adb /runtime/usr/bin/
cp -L /lib64/ld-linux-x86-64.so.2 /runtime/lib64/
ldd /usr/bin/adb /usr/local/bin/python3.12 /usr/local/lib/python3.12/lib-dynload/*.so > /tmp/linked
awk '$3 ~ /^\/(usr\/)?lib\/x86_64-linux-gnu\// {print $3}' /tmp/linked | sort -u | xargs cp -L -t "/runtime$lib"
# Python 扩展和 DNS 解析还会在运行时加载这些库。
for soname in libstdc++.so.6 libgcc_s.so.1 libgomp.so.1 libdl.so.2 libpthread.so.0 librt.so.1 libresolv.so.2 libutil.so.1 libnss_dns.so.2 libnss_files.so.2; do
    cp -L "$lib/$soname" "/runtime$lib/"
done
ln -s /usr/local/lib/libpython3.12.so.1.0 "/runtime$lib/libpython3.12.so.1.0"
SH

FROM alpine:3.25 AS runtime-alpine
LABEL org.opencontainers.image.title="ALAS-Alpine-Runtime"
RUN apk add --no-cache bash ca-certificates curl git iproute2 tzdata
COPY --from=glibc /runtime/ /
COPY --from=runtime-slim /usr/local/ /usr/local/
COPY --from=runtime-slim /opt/ /opt/
ENV SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt \
    SSL_CERT_DIR=/etc/ssl/certs

FROM runtime-${RUNTIME} AS final
LABEL org.opencontainers.image.source="https://github.com/NEANC/Linux-X86-Conda-or-Pixi-ALAS"

ENV ALAS_DIR=/AzurLaneAutoScript \
    LANG=C.UTF-8 \
    VIRTUAL_ENV=/opt/venv \
    PATH="/opt/venv/bin:${PATH}" \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    UV_PYTHON_DOWNLOADS=never

COPY --chmod=755 Docker/entrypoint.sh /usr/local/bin/entrypoint.sh
WORKDIR /AzurLaneAutoScript
EXPOSE 22267
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["start"]
