# ALAS-Alpine-Runtime

从 `v0.2.0` 起，Alpine 镜像从 `ghcr.io/neanc/alas-pixi-alpine` 迁移到 `ghcr.io/neanc/alas-alpine-runtime`。旧地址保留历史版本。使用旧版 Compose 的用户需要更新 `image` 字段。新地址的 `latest` 跟随稳定版，也可以固定版本。

```bash
docker pull ghcr.io/neanc/alas-alpine-runtime:v0.2.0
```

镜像面向 Linux x86-64，默认使用 Alpine 3.25 和 glibc，也可选用 Debian Slim。构建时由 uv 将 Python 3.12 的依赖安装到 `/opt/venv`。启动时直接运行 `python gui.py`，只需要挂载 [AzurLaneAutoScript](https://github.com/LmeSzinc/AzurLaneAutoScript) 目录。

两个镜像使用同一份 [ALAS-Wheels 离线包](https://github.com/NEANC/ALAS-Wheels/releases/tag/cp312-runtime-1)，包含 72 个 wheel。OpenCV、MXNet 和 CnOCR 使用 ALAS 专用版本。镜像使用 CPU 识别，当前不支持 NPU。请保留原有环境，核对常用任务后再切换。建议只在受信任的网络中开放 WebUI。

## 本地构建并启动

在本仓库根目录执行以下命令。已有 ALAS 仓库时，跳过克隆步骤，把 `ALAS_REPO_PATH` 设为原仓库的绝对路径。

```bash
git clone https://github.com/LmeSzinc/AzurLaneAutoScript.git ../AzurLaneAutoScript
export ALAS_REPO_PATH="$(cd ../AzurLaneAutoScript && pwd)"

docker build -f Docker/Dockerfile -t ghcr.io/neanc/alas-alpine-runtime:latest .
docker compose -f Docker/docker-compose.yml up -d --pull never
docker compose -f Docker/docker-compose.yml logs -f
```

打开 [ALAS WebUI](http://localhost:22267/)。Compose 默认监听宿主机的 22267 端口。只允许本机访问时，将端口映射改为 `127.0.0.1:22267:22267`。

首次构建需要 BuildKit 访问镜像仓库、系统软件源和 GitHub Releases。本机无需另外安装 Python 或 uv。如需为系统包安装设置代理，在 `docker build` 中加入 `--build-arg HTTP_PROXY=http://proxy:8080 --build-arg HTTPS_PROXY=http://proxy:8080`。远程 `ADD` 下载使用构建器自身的网络配置。

## 选用 Debian Slim

先按上文设置 `ALAS_REPO_PATH`，停止使用同一目录或端口的旧容器。以下命令使用独立的本地标签，按 Ctrl+C 结束试用。

```bash
docker build -f Docker/Dockerfile --build-arg RUNTIME=slim -t alas-runtime:slim .
docker run --rm --name alas-slim \
  -v "$ALAS_REPO_PATH:/AzurLaneAutoScript" \
  -p 127.0.0.1:22267:22267 -e TZ=Asia/Shanghai alas-runtime:slim
```

原生 Alpine 使用 musl，当前 PyAV 和自编译的 Linux wheel 依赖 glibc。因此 Alpine 版从 Slim 构建阶段复制 Python、uv、虚拟环境、ADB 及所需的 glibc 库。升级 Python 或二进制依赖后，需要重新验证这些库是否齐全。

### 体积对比

以下数据来自同一台 Linux x86-64 虚拟机。镜像大小取自 `docker image inspect` 的 `.Size`，归档大小用 `docker save | gzip -6` 测量。两项均不含挂载的 ALAS 仓库。

| 运行环境 | 镜像 | 压缩归档 |
| --- | ---: | ---: |
| 旧版 Alpine + Pixi | 1450.7 MiB | 未测 |
| Slim + Python 3.12，原在线安装方式 | 793.9 MiB | 未测 |
| Slim + Python 3.12，精简离线包 | 708.6 MiB | 255.8 MiB |
| Alpine + glibc + Python 3.12，精简离线包 | 578.8 MiB | 212.1 MiB |

Slim 更换依赖后减少 85.3 MiB（10.7%）。使用同一离线包时，Alpine 比 Slim 再少 129.7 MiB。两个镜像都通过了 Compose 启动、WebUI、H.264 解码和 OCR 测试。

#### 历史运行环境

下面按导出文件内容统计，口径与镜像大小不同。表中的 Python 3.12 使用早期的三款 ALAS 专用 wheel，其余依赖来自 PyPI。

| Linux x86-64 运行环境 | 文件内容合计 | gzip 级别 6 |
| --- | ---: | ---: |
| 旧版 Alpine + Pixi + Python 3.7.6 | 1450.6 MiB | 528.7 MiB |
| Debian Slim + uv + Python 3.8.20，原依赖 | 1038.6 MiB | 363.5 MiB |
| Alpine 3.25 + glibc + uv + Python 3.8.20，原依赖 | 913.2 MiB | 320.9 MiB |
| Debian Slim + uv + Python 3.12.16，早期组合 | 789.3 MiB | 279.3 MiB |
| Alpine 3.25 + glibc + uv + Python 3.12.16，早期组合 | 663.9 MiB | 236.6 MiB |

3.12 使用 [Linux 运行环境实测](https://github.com/NEANC/ALAS-Wheels/actions/runs/52120340991) 中的运行层和同一份 72 项依赖锁，按 `docker export` 内普通文件的内容字节求和，并对导出归档做 gzip 压缩。测试期间直接挂载已校验的 wheel，未计入挂载的 ALAS 源码和实际部署用的入口脚本。两种底座的 `/opt/venv` 都约为 541.6 MiB，原 3.8 镜像约为 794.3 MiB。新版的 Alpine 组合比 Slim 少约 125.4 MiB。

历史数据来自 2026-05-25 构建的 Pixi 镜像和在 QEMU 中按 Dockerfile 分阶段组装的 3.8 环境。历史归档统一过文件元数据，跨版本压缩体积仅供参考。镜像分层和宿主机文件系统也会影响实际占用。

在 GitHub Actions 手动运行「Docker 构建与发布」时，可分别选择 `slim` 和 `alpine`。构建摘要列出 `docker image inspect` 报告的大小和 `docker save | gzip -6` 的归档大小。手动运行只构建和测试，不发布。

## 使用已发布镜像

将挂载路径替换为存放 `gui.py` 的目录。

```bash
docker run -d --name alas \
  -v /path/to/AzurLaneAutoScript:/AzurLaneAutoScript \
  -p 127.0.0.1:22267:22267 \
  -e TZ=Asia/Shanghai \
  --restart unless-stopped \
  ghcr.io/neanc/alas-alpine-runtime:latest
```

## 迁移和配置

- 先停止旧容器，备份 `config/deploy.yaml`，再挂载原 ALAS 目录。移除旧 Compose 中单独挂载虚拟环境的配置即可，无需删除历史文件或卷。
- 首次启动从 `config/deploy.template-linux.yaml` 创建 `config/deploy.yaml`。使用国内源时，可在首次启动前设置 `DEPLOY_TEMPLATE=config/deploy.template-linux-cn.yaml`。
- 启动脚本会更新配置中的 Git、Python、ADB 路径，将 `InstallDependencies` 设为 `false`，并根据 `HTTP_PROXY` 或 `HTTPS_PROXY` 设置 `GitProxy`。未设置代理时该项为 `null`。可用 `NO_PROXY=localhost,127.0.0.1` 指定直连地址。代理地址会写入挂载目录，请注意保护凭据。
- 更新 ALAS 源码后如需新依赖，请重建或拉取新版镜像并重新创建容器。挂载目录中的 Python 虚拟环境不会参与启动。

## 更新和验证依赖

构建器先校验 `ALAS-cp312-linux_x86_64.zip` 的 SHA-256。安装阶段禁用网络，uv 只读取包内的 `requirements.txt` 和 wheel，逐项核对哈希并执行 `uv pip check`。ZIP 和解压目录仅在构建时使用。

升级时从 [ALAS-Wheels 发布页](https://github.com/NEANC/ALAS-Wheels/releases) 取得对应架构的 ZIP 和 `SHA256SUMS`，同步更新 [Dockerfile](./Dockerfile) 里的下载地址和 `ADD --checksum`，重新构建并验证两个镜像。仓库中的 [requirements.in](./requirements.in) 和 [requirements.txt](./requirements.txt) 保留供旧版在线安装方式参考，修改它们不会改变镜像。

在运行中的容器上验证精简包构建号、WebUI、根证书加载、H.264 分片解码、PNG 编解码和 ALAS 数字识别模型。试用 Slim 时将容器名 `alas` 替换为 `alas-slim`。

```bash
docker exec alas uv pip check
curl --fail --silent --show-error --output /dev/null http://127.0.0.1:22267/
docker exec -i alas python - < Docker/test.py
```
