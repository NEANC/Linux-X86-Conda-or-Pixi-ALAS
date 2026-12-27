#!/bin/sh
set -eu

ALAS_DIR="${ALAS_DIR:-/AzurLaneAutoScript}"
DEPLOY_TEMPLATE="${DEPLOY_TEMPLATE:-config/deploy.template-linux.yaml}"

# 首次启动使用 ALAS 的模板，已存在的配置只更新容器运行所需的字段。
configure_deploy() {
    if [ ! -f config/deploy.yaml ]; then
        cp "$DEPLOY_TEMPLATE" config/deploy.yaml
    fi

    # 依赖随镜像更新，避免 ALAS 更新时按上游旧版清单重新安装。
    sed -i \
        -e 's|^\([[:space:]]*GitExecutable:\).*|\1 /usr/bin/git|' \
        -e 's|^\([[:space:]]*PythonExecutable:\).*|\1 python|' \
        -e 's|^\([[:space:]]*AdbExecutable:\).*|\1 /usr/bin/adb|' \
        -e 's|^\([[:space:]]*InstallDependencies:\).*|\1 false|' \
        config/deploy.yaml
}

# 同步代理环境变量与 ALAS 使用的 GitProxy，不在日志中输出代理凭据。
configure_proxy() {
    export http_proxy="${HTTP_PROXY:-${http_proxy:-}}"
    export https_proxy="${HTTPS_PROXY:-${https_proxy:-$http_proxy}}"
    export no_proxy="${NO_PROXY:-${no_proxy:-}}"
    export HTTP_PROXY="$http_proxy" HTTPS_PROXY="$https_proxy" NO_PROXY="$no_proxy"
    proxy=$(printf '%s' "${http_proxy:-${https_proxy:-null}}" | sed 's/[\\&|]/\\&/g')
    sed -i "s|^\([[:space:]]*GitProxy:\).*|\1 $proxy|" config/deploy.yaml
}

# 支持默认启动、传入 WebUI 参数和直接执行诊断命令。
case "${1:-}" in
    start) shift ;;
    ""|-*) ;;
    *) exec "$@" ;;
esac

cd "$ALAS_DIR"
if [ ! -f gui.py ]; then
    echo "未找到 $ALAS_DIR/gui.py，请将 AzurLaneAutoScript 仓库挂载到 $ALAS_DIR" >&2
    exit 1
fi

configure_deploy
configure_proxy
if [ -e .git ]; then
    git config --global --add safe.directory "$ALAS_DIR"
fi

exec python gui.py "$@"
