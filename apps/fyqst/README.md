# 绯雨骑士团

Node 6.9.5 起 7 个进程 + PHP 站点 + MariaDB，全部塞进一个容器。

## 端口

| 用途 | 端口 |
|---|---|
| 网页 | 8888 |
| 主服 / 版本 / 视图 | 9901 / 9902 / 9903 |
| 日志 | 7000 |
| 城战 | 10001 |
| 游戏服 | 20001 |
| 战斗服 | 9001–9005 |
| 数据库 | 3306 |

## 数据库

7 个库：`account` `gmdbyzf` `ttf_ly_game1` `ttf_ly_gamelog` `ttf_ly_login` `ttf_ly_main` `ttf_ly_osadmin`
root 密码 `pwd123456`，SQL 在 `Server/sql/`。

登录走 `game.php`：账号不存在会自动注册，密码 md5 存储，签名
`md5("account=<账号>&time=<时间戳>&key=QQ436043762")`。

## 这套特有的坑

- `s.sh` 写死 `cd /Server/uc`，所以源码必须铺在 `/Server`，不能换路径。
- 7 个 Node 进程启动时都会重写 `config/db.json`，**必须间隔 6 秒逐个起**，
  否则互相覆盖，serverApp 会拿到空账号连库失败。
- H5 页面在 8888、接口在 9901/9902，跨端口必须给 versionApp / mainApp 注入 CORS。
- 服务器地址除了 22 个文件，还存了两张表：
  `ttf_ly_main.uw_battles_group.battleHost`、`ttf_ly_login.uw_server_info.host/host2`。
