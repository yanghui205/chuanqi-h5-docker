# 踩坑清单

这十来个问题都是实际跑起来撞到的，不是理论推演。症状 → 原因 → 已采取的处理，按这个顺序排。

## 1. 表名大小写不匹配

**症状**：登录后报 `Table 'xxx.uw_guildBattle_record' doesn't exist`，但库里明明有。
**原因**：源码用驼峰表名，Linux 上 MariaDB 默认 `lower_case_table_names=0`，区分大小写。
**处理**：镜像里写死 `lower_case_table_names=1`。**注意**：这个参数必须在**首次初始化数据目录前**设置，
已经建好 datadir 再改，mariadbd 会拒绝启动。所以容器第一次跑之前数据卷必须是空的。

## 2. 加了 `character-set-server=utf8` 导致数据库起不来

**症状**：`COLLATION 'utf8mb4_general_ci' is not valid for CHARACTER SET 'utf8mb3'`，然后 `Aborting`。
**原因**：MariaDB 10.6 默认 servre charset 是 utf8mb4，你又把 server charset 改成 utf8，
系统表里已有的 utf8mb4 collation 就对不上了。
**处理**：**不要**设 `character-set-server`。需要 utf8 的库单独 `CREATE DATABASE ... CHARACTER SET utf8` 即可。

## 3. PHP 8 里 `mysql_*` 函数全没了

**症状**：`Call to undefined function mysql_connect()`。
**原因**：PHP 7.0 起 `mysql_*` 扩展被移除，老站（2014–2018 年的源码）全是这套函数。
**处理**：`shim.php` 用 `auto_prepend_file` 全局预加载，把 `mysql_*` 转发到 `mysqli_*`，
不用改一行站点源码。

## 4. 匿名账号让 root 从 127.0.0.1 连不进来

**症状**：`ERROR 1130 (HY000): Host '127.0.0.1' is not allowed to connect`。
**原因**：`mariadb-install-db` 会生成 `''@localhost`、`''@<主机名>` 这类匿名账号，
MySQL 的权限匹配是「越具体越优先」，匿名账号比 `root@127.0.0.1` 更早命中。
**处理**：初始化时 `DELETE FROM mysql.user WHERE User NOT IN ('root','mariadb.sys','mysql')`，
并且**初始化这一步走 socket 而不是 TCP**（socket 不受 host 匹配影响）。

## 5. 状态码 403 "Access denied."

**症状**：网页能开，点进去 403，nginx 日志里 `Access denied.`
**原因**：源码 zip 解出来权限是 600/700，nginx 和 php-fpm 跑的是 `www-data`，读不到文件。
**不是**数据库问题，别去查库。
**处理**：`chmod -R a+rX /www`。命令执行很久是正常的（冰雪站点 1.1G），
所以入口脚本加了 `.perm_done` 标记，只做一次。

## 6. 状态码 500 且日志提到 `open_basedir restriction`

**症状**：接口 500，nginx error.log 里
`open_basedir restriction in effect. File(/www/shim.php) is not within the allowed path(s)`。
**原因**：部分源码目录自带 `.user.ini`，里面设了 `open_basedir` 只允许站点自己的目录，
把全局预加载的兼容层挡在外面，`auto_prepend_file` 直接失败。
**处理**：入口脚本启动时 `find /www -name ".user.ini" -delete`。

## 7. C++ 进程报 `libmysqlclient.so.16: cannot open shared object file`

**症状**：大天使/冰雪的四个二进制一启动就退，日志就这一行。
**原因**：CentOS 6 时代编译的，依赖 MySQL 5.1 的客户端库，Ubuntu 22.04 早就没有这个版本。
**处理**：大天使源码包 `usr/lib64/` 里自带，复制进镜像的 `/usr/lib64`；
冰雪包里没有，借用大天使那份。**关键**：`/usr/lib64` 不在 Ubuntu 默认的库搜索路径，
必须 `echo /usr/lib64 > /etc/ld.so.conf.d/lib64.conf && ldconfig`，光 `COPY` 进去没用。

## 8. 跨端口 CORS 被拦

**症状**：页面能加载，但登录按钮点了没反应，控制台 `blocked by CORS policy`。
**原因**：H5 页面在一个端口（如 8888），接口在另一个端口（如 9901），浏览器视为跨域。
**处理**：给 Node 的 versionApp / mainApp 注入 CORS 中间件（Dockerfile 里做了）。

## 9. 服务器地址改不全，进游戏卡在「连接中」

**症状**：能登录、能选服，点「开始游戏」转圈。
**原因**：地址不只写在文件里。数据库表里也存了一份：
- 绯雨：`ttf_ly_main.uw_battles_group.battleHost`、`ttf_ly_login.uw_server_info.host/host2`
- 九州：`backstage.ny_server_config` 的 `ip` / `login_host` / `api_url` / `domain`
**处理**：入口脚本每次启动都 UPDATE 一遍，跟着 `GAME_IP` 走。

## 10. Node 老版本下载龟速

**症状**：`curl https://nodejs.org/...` 只有 5.7KB/s，几十兆的包要下半小时。
**处理**：换 `registry.npmmirror.com/-/binary/node/v6.9.5/...`，秒级完成。

## 11. Docker Hub 拉基础镜像卡死

**症状**：`docker pull ubuntu:22.04` 卡在 2.1MB / 30MB 不动。
**处理**：`/etc/docker/daemon.json` 配国内镜像源：

```json
{
  "registry-mirrors": [
    "https://docker.m.daocloud.io",
    "https://docker.1ms.run",
    "https://dockerproxy.com"
  ]
}
```

改完 `sudo systemctl restart docker`。

## 12. 七个 Node 进程抢着写同一份配置

**症状**：绯雨能起进程，但 serverApp 连库账号是空字符串。
**原因**：7 个进程启动时都会重写 `config/db.json`，`s.sh` 里 `sleep 1` 太短，互相覆盖。
**处理**：入口脚本改成 `start_node` 函数，每个隔 6 秒。
