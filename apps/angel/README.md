# 大天使之剑

C++ 四进程（dbserver / gameworld / loggerserver / gateway）+ PHP 站点 + MariaDB。

## 端口

| 用途 | 端口 |
|---|---|
| 网页 | 81 |
| 数据服 | 5007 |
| 网关内部 | 6007 |
| 日志 | 7007 |
| 客户端网关 | 9007 |
| 数据库 | 3307 |

## 数据库

`actor` `h5` `globaldata_bt`，root 密码 `0987abc123`。
配置里写的是加密串 `jdusVRPm8XI+vYJb5gNZiw==`，旁边注释有明文。

## 这套特有的坑

- 服务端必须在 `/data/<name>/` 下启动，`start_server.sh` 用 `awk -F/ '{print $3}'`
  解析路径，搬到别的层级会找不到配置。
- 四个二进制依赖 `libmysqlclient.so.16`，源码包 `usr/lib64/` 里自带；
  放进 `/usr/lib64` 还要写 `/etc/ld.so.conf.d/lib64.conf` 才生效（该目录不在默认搜索路径）。
- `GameWorld.txt` 里 GlobalSQL 的 Host 写死 `1.1.1.1`，要改回 `127.0.0.1`。
- 客户端服务器列表在 `www/wwwroot/angel/login_bt.json`，格式 `"主干|3|<IP>:9007"`。
- 源码 zip 是三层：外层 → `angel.zip` + `sql.zip` + 一个乱码名 txt。
