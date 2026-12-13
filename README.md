# 传奇 H5 四套服务端 · Docker 一键部署

把四套传奇类 H5 页游服务端（PHP/Node/C++ 混合环境）打包成各自独立的 Docker 镜像，
在**一台 Linux 机器**上全部跑起来，浏览器打开即可进游戏。

仓库只放**构建文件与脚本**，源码包放在本仓库的 Release（公开可下，分卷 + sha256 校验），
镜像在目标机器上现场构建。clone 下来只有 100KB 左右，换机器部署也不用搬运大文件，更不依赖任何网盘。

## 覆盖的四套

| 目录 | 游戏 | 网页端口 | 说明 |
|---|---|---|---|
| `apps/fyqst` | 绯雨骑士团 | 8888 | Node 6.9.5 七进程 + PHP 登录接口 |
| `apps/angel` | 大天使之剑 | 81 | C++ 四进程 + PHP 后台，需 libmysqlclient.so.16 |
| `apps/bxcq` | 复古冰雪传奇 | 8080 | C++ 多进程 + PHP 列表接口 |
| `apps/jz` | 九州八荒录 | 88 | Node 10 + Redis + PHP，后台在 89 |

另外两套不在本仓库范围内：**04 万灵山海**（服务端主包 `wlsh.zip` 8.39GB 缺失，暂无源码可构建）、
**05 完美传奇**（Windows 一键端，不是 Linux 服务端）。

## 目录结构

```
chuanqi-h5-docker/
├── deploy.sh              # 唯一入口：check / fetch / build / run / stop / status / logs / clean
├── docker-compose.yml     # 可选编排方式（deploy.sh 走的是 docker run）
├── .env.example           # 配置模板，复制成 .env
├── apps/                  # 每套一个文件夹：Dockerfile + entrypoint + nginx + PHP 兼容层 + 说明
│   ├── fyqst/
│   ├── angel/
│   ├── bxcq/
│   └── jz/
├── scripts/               # lib.sh 公共函数 + fetch/build/run/stop/logs/status/clean 分步脚本
└── docs/                  # 端口表、架构说明、踩坑记录、源码包托管说明
```

## 快速开始

```bash
git clone https://github.com/yanghui205/chuanqi-h5-docker.git
cd chuanqi-h5-docker
chmod +x deploy.sh scripts/*.sh   # 仓库里的脚本不带执行位，clone 后补一下

cp .env.example .env
vim .env          # 一般只改 GAME_IP 就行，源码会自动从 Release 拉

./deploy.sh            # = 检查环境 → 拉源码 → 构建镜像 → 启动容器
./deploy.sh fyqst      # 只部署一套
./deploy.sh status     # 看状态
./deploy.sh logs       # 看某一套日志
./deploy.sh clean      # 构建完回收源码副本（镜像不受影响）
./deploy.sh stop       # 停容器（数据库卷保留）
```

首次构建会比较久（要下载基础镜像 + 装 PHP/MariaDB + 解压源码），四套全量大约 30–60 分钟。
建库导数据在容器首次启动时进行，1–3 分钟后才能进游戏。

## GAME_IP 怎么填

这个值会写进服务端的服务器列表、客户端配置和数据库，决定**玩家从哪个地址连进来**：

- 只在本机浏览器玩 → `127.0.0.1`（前后端同机，完全够用，不需要公网 IP）
- 手机 / 局域网其它设备玩 → 服务器局域网 IP，例如 `192.168.1.43`
- 外网玩 → 公网 IP 或域名

改了 `GAME_IP` 需要重建镜像（`./deploy.sh build`）或至少重启容器让 entrypoint 重新改写地址。

## 源码从哪来

按优先级：

1. `LOCAL_SRC` 指向的本地目录（里面放 `fyqst.zip` / `jz.zip` / `angel.zip` / `bxcq.zip`，或已解压的目录）
2. `.state/src` 里上次拉取的缓存
3. **本仓库的 Release**（默认，公开可下）：整包直下；若只有分卷则按 `part-aa` / `part-ab` 顺序拉取再 `cat` 合并；下完一律用 `scripts/source-sha256.txt` 校验，对不上直接报错，不会拿半截包去构建
4. 123 网盘 WebDAV（仅兜底，`WEBDAV_USER` + `WEBDAV_PASS` 用的是**应用密码**不是登录密码）

源码包体积 5.4G，其中冰雪 3.2G 超过 GitHub 单文件 100MB 限制，所以放在 Release 并按 1.8G 分卷。
维护时按 `docs/source-release.md` 把 5 个文件传进 Release 打 `src-v1` 标签即可，新机器 clone 后一条命令全自动。

## 构建完回收空间

拉源码 → 构建镜像 → 起容器之后，`apps/*/Server|www|data|home` 这些源码副本和 `.state` 里的缓存就没用了，镜像已经把它们固化进去：

```bash
./deploy.sh clean                      # 清源码副本 + 解压中间产物
./deploy.sh clean --all --build-cache  # 连 5.4G 源码包缓存和 docker 构建缓存一起清，通常能腾出 15G+
```

镜像、容器、数据库卷都不动，清完照样能玩。

## 系统要求

- Linux，x86_64，Docker 20.10+
- 磁盘：四套镜像 + 数据库约 30G 起（bxcq 单套镜像接近 10G）
- 内存：四套同时跑建议 4G 以上；2G 机器请一次只跑一到两套

端口占用、库名密码、每套特有的坑，见 `docs/` 与各 `apps/<name>/README.md`。