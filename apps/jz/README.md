# 九州八荒录

Node 10.16.3（gate/db/map/logic/center）+ Redis + PHP 站点 + PHP 后台 + MariaDB。

## 端口

| 用途 | 端口 |
|---|---|
| 网页 | 88 |
| 后台 | 89 |
| 客户端 | 8010 |
| 内部 | 8011–8015 |
| Redis | 6379（仅容器内） |
| 数据库 | 3309 |

启动方式：`cd /home/server/publish/tool && node start.js`，读同目录 `server.json`。

## 数据库

`backstage` `game_1` `game_admin` `account`，root 密码 `pwd123456`。
注意 `ny_server_config` 表里原本存的是 `123456`，入口脚本会 UPDATE 成实际密码。

## 后台账号

`web/config.php` 里 GM 账号 `tianyu01` / `10mrfF9xIPj1`，
另有 gmuser `tianyu01` / `FYXRrrLH8175`。

## 这套特有的坑

- 服务器地址不只在文件里，`backstage.ny_server_config` 的
  `ip` / `login_host` / `api_url` / `domain` / `mysql_passwd` 都要改。
- 这套是唯一用 Redis 的，`6379` 在 host 网络下会和其他套冲突（目前只有它用）。
- 原来的 `81` 端口是单服入口，这里让给大天使，避免 host 网络撞端口。
