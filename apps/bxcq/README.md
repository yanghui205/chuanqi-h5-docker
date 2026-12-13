# 复古冰雪传奇

C++ 两组进程（`data/build` 的 AM/Back/Logger/Name/Session + `data/Debug` 的 DB/Gateway/Logic）+ PHP 站点 + MariaDB。

## 端口

| 用途 | 端口 |
|---|---|
| 网页 | 8080（原站跑 80） |
| 客户端网关 | 1001 / 1002 |
| 内部 | 23102 / 31000 / 32102 / 34000 / 35000 / 36000 |
| 数据库 | 3308 |

## 数据库

9 个库：`actor_c1001` `actor_cross1` `log_s1` `mmo_account` `bx_web`
`zgame_amdb` `zgame_command` `zgame_name` `actor_c1002`，root 密码 `123456`。
`actor_c1002` 没有独立 SQL，复用 `actor_c1001.sql`。

## 这套特有的坑

- 包内**没有** `libmysqlclient.so.16`，要从大天使的包借用（`fetch-source.sh` 已自动处理）。
- 站点目录自带 `.user.ini` 设了 `open_basedir`，会把 PHP8 兼容层 `shim.php` 挡在外面，
  表现是 `GetServerList.php` 直接 500。入口脚本会删掉它。
- 前端 `index.js` 里 `window.serviceListdUrl="http://<原IP>/GetServerList.php"`、
  `gongGaoUrl` 同理，端口要从 80 换成 8080。
- 服务器列表在 `GetServerList.php` 里硬编码 JSON（`srvaddr` / `srvport`）。
