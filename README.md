# 传奇 H5 四套服务端 · Docker 一体化镜像

把四套老页游服务端（PHP + Node + CentOS 时代的 C++ 二进制 + MySQL）各自封进**一个容器**，
基础镜像统一 `ubuntu:22.04`，一条 `docker run` 起全套，换机器只改一个 `GAME_IP`。

> 仓库只包含**容器化工程**（Dockerfile / 入口脚本 / 站点配置 / 兼容层 / 一键脚本）。
> 游戏源码与美术资源体积 344MB–3.3GB 且属第三方素材，不在此仓库内，用 `scripts/fetch-source.sh`
> 从你自己的网盘拉取后放进构建上下文即可。

## 四套一览

| 目录 | 名称 | 技术栈 | 网页端口 | 客户端网关 | 数据库端口 | 镜像 |
|---|---|---|---|---|---|---|
| `fyqst` | 绯雨骑士团 | Node 6.9.5 × 7 进程 + PHP | 8888 | 9901 / 20001 / 9001-9005 | 3306 | `fyqst-h5:1.0` |
| `angel` | 大天使之剑 | C++ 四进程 + PHP | 81 | 9007 | 3307 | `angel-h5:1.0` |
| `bxcq` | 复古冰雪传奇 | C++ 两组进程 + PHP | 8080 | 1001 / 1002 | 3308 | `bxcq-h5:1.0` |
| `jz` | 九州八荒录 | Node 10.16.3 + Redis + PHP | 88（后台 89） | 8010 | 3309 | `jz-h5:1.0` |

四套都用 `--network host`，所以**各自的 MySQL 端口必须错开**（3306/3307/3308/3309），
入口脚本会把端口同步进服务端配置、PHP ini 与站点 DSN，不用手工改。

## 快速开始

```bash
git clone https://github.com/yanghui205/chuanqi-h5-docker.git
cd chuanqi-h5-docker

# 1) 拉源码（123 网盘 WebDAV，应用密码在网盘「安全设置-应用密码」里生成）
export WEBDAV_USER=你的网盘账号
export WEBDAV_PASS=你的应用密码
./scripts/fetch-source.sh all

# 2) 构建
./scripts/build-all.sh all

# 3) 起服务（同机试玩用 127.0.0.1；手机/局域网访问填本机局域网 IP）
GAME_IP=192.168.1.43 ./scripts/run-all.sh all
```

只想跑一套：`./scripts/fetch-source.sh fyqst && ./scripts/build-all.sh fyqst && GAME_IP=127.0.0.1 ./scripts/run-all.sh fyqst`

## GAME_IP 到底填什么

客户端 JS 里的地址是**浏览器/手机去连的地址**，不是容器内部互访地址，所以：

- 只在服务器本机浏览器玩 → `127.0.0.1` 完全够用，不需要公网 IP
- 手机或同局域网其它电脑玩 → 填服务器局域网 IP（如 `192.168.1.43`）
- 外网玩 → 填公网 IP 或域名，并在路由器/安全组放行对应端口

服务端进程之间一律走 `127.0.0.1`，与 `GAME_IP` 无关。

## 数据持久化

数据库落在宿主机 `~/game-data/<名字>-mysql`，容器删了数据还在。
想重置某套：删掉对应目录后重新 `run`，入口脚本会重新建库导数据。

## 老代码踩过的坑（都已写进脚本）

1. **表名大小写**：源码用 `uw_guildBattle_record` 这类驼峰表名，Linux 上 MariaDB 默认区分大小写。
   必须 `lower_case_table_names=1`，且**首次开启要重建 datadir**，后加无效。
2. **不能设 `character-set-server=utf8`**：与 utf8mb4 默认 collation 冲突，MariaDB 直接 Aborting。
3. **PHP 8 删了 `mysql_*`**：老站全用这套函数，用 `shim.php` + `auto_prepend_file` 做兼容层转发到 mysqli。
4. **匿名账号**：`mariadb-install-db` 会带出 `''@localhost`，它优先匹配导致 root 从 127.0.0.1 连入被拒；
   初始化时删掉非系统账号，且初始化走 socket 而不是 TCP。
5. **解包权限**：源码解出来是 600/700，nginx/php-fpm 的 www-data 读不到会报 403「Access denied.」——
   这是文件权限问题，不是数据库问题，容易误判。入口脚本统一 `chmod -R a+rX`（只做一次）。
6. **跨端口 CORS**：H5 页面端口与接口端口不同，Node 侧要注入 CORS 中间件。
7. **IP 不只在文件里**：数据库表里也存着服务器地址（如 `uw_server_info.host`、`ny_server_config.ip`），
   入口脚本一并 UPDATE。
8. **`libmysqlclient.so.16`**：CentOS 时代的二进制依赖它，Ubuntu 22.04 已无此版本；
   大天使源码包自带，复制进 `/usr/lib64` 后还要写 `ld.so.conf.d` 才生效（该目录不在默认搜索路径）。
9. **Node 老版本下载**：nodejs.org 直连只有几 KB/s，改从 npmmirror 拉，秒级完成。
10. **多进程启动竞争**：绯雨 7 个 Node 进程启动时都会重写同一份 `config/db.json`，
    必须逐个启动、间隔 6 秒，否则互相覆盖导致连库账号为空。

## 资源占用

单套约 300–600MB 内存。四套同时跑建议 4GB 以上内存 + 30GB 磁盘；
2 核 4GB 的小机器建议一次只跑一到两套。

## 免责声明

仅供本地学习与技术研究，请勿用于商业运营。游戏源码与资源版权归原厂商所有。
