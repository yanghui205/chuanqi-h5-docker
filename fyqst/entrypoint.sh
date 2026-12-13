#!/bin/bash
# 容器入口：初始化数据库 → 替换地址 → 拉服务
set -u
export PATH=/opt/node-v6.9.5-linux-x64/bin:$PATH

GAME_IP="${GAME_IP:-127.0.0.1}"     # 客户端访问用的地址；同机浏览器填 127.0.0.1，手机/LAN 填局域网 IP
WEB_PORT="${WEB_PORT:-8888}"
DBS="account gmdbyzf ttf_ly_game1 ttf_ly_gamelog ttf_ly_login ttf_ly_main ttf_ly_osadmin"

echo "== 启动参数：GAME_IP=$GAME_IP WEB_PORT=$WEB_PORT =="

# ---------- 1. 数据库初始化（首次） ----------
if [ ! -d /var/lib/mysql/mysql ]; then
  echo "== 首次初始化数据库 =="
  mariadb-install-db --user=mysql --datadir=/var/lib/mysql >/dev/null 2>&1
fi
mkdir -p /run/mysqld && chown mysql:mysql /run/mysqld
nohup mariadbd --user=mysql >/var/log/mysqld.log 2>&1 &

for i in $(seq 1 60); do
  mysqladmin ping >/dev/null 2>&1 && break
  sleep 1
done

if [ ! -f /var/lib/mysql/.game_ready ]; then
  echo "== 建库导数据 =="
  # mariadb-install-db 会带出匿名账号和系统账号，它们优先匹配会让 root 从 127.0.0.1 连进来被拒
  mysql -uroot <<'SQL'
DELETE FROM mysql.user WHERE User NOT IN ('root','mariadb.sys','mysql');
ALTER USER 'root'@'localhost' IDENTIFIED VIA mysql_native_password USING PASSWORD('pwd123456');
CREATE USER IF NOT EXISTS 'root'@'127.0.0.1' IDENTIFIED BY 'pwd123456';
GRANT ALL PRIVILEGES ON *.* TO 'root'@'127.0.0.1' WITH GRANT OPTION;
CREATE USER IF NOT EXISTS 'root'@'%' IDENTIFIED BY 'pwd123456';
GRANT ALL PRIVILEGES ON *.* TO 'root'@'%' WITH GRANT OPTION;
FLUSH PRIVILEGES;
SQL
  for db in $DBS; do
    mysql -uroot -ppwd123456 -e "CREATE DATABASE IF NOT EXISTS \`$db\` DEFAULT CHARACTER SET utf8;" 2>/dev/null
    [ -f "/Server/sql/$db.sql" ] && mysql -uroot -ppwd123456 "$db" < "/Server/sql/$db.sql" 2>/dev/null && echo "导入 $db OK"
  done
  touch /var/lib/mysql/.game_ready
fi

# ---------- 1.5 文件权限：源码解包后是 600/700，nginx 与 php-fpm 用 www-data 读不到 ----------
# 源码自带的 .user.ini 会设 open_basedir，把兼容层挡在外面导致 PHP 500
find /www /home/web /home/admin_www -name ".user.ini" -delete 2>/dev/null || true
chmod 644 /www/shim.php
if [ ! -f /var/lib/mysql/.perm_done ]; then chmod -R a+rX /www; touch /var/lib/mysql/.perm_done; fi
chmod -R a+rwX /Server/startlog /Server/s1/logs 2>/dev/null || true

# ---------- 2. 每次启动都按 GAME_IP 校正地址 ----------
echo "== 校正地址 -> $GAME_IP =="
# 内部互调固定本机
sed -i -E "s/\"mainHttpHost\"[[:space:]]*:[[:space:]]*\"[^\"]*\"/\"mainHttpHost\":\"127.0.0.1\"/" /Server/uc/env-cfg/*.js
sed -i -E "s/\"logHost\"[[:space:]]*:[[:space:]]*\"[^\"]*\"/\"logHost\":\"127.0.0.1\"/" /Server/uc/env-cfg/*.js
sed -i -E "s/\"adminIps\"[[:space:]]*:[[:space:]]*\"[^\"]*\"/\"adminIps\":\"$GAME_IP\"/" /Server/uc/env-cfg/server_cfg.js
# 客户端可见
sed -i -E "s/\"httpHost\"[[:space:]]*:[[:space:]]*\"[^\"]*\"/\"httpHost\":\"$GAME_IP\"/" /Server/uc/versions/*.json
sed -i -E "s#//[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+:9902#//$GAME_IP:9902#g" /www/wwwroot/www/game.html
# 数据库里的战斗服、登录服地址
mysql -uroot -ppwd123456 -e "
  UPDATE ttf_ly_main.uw_battles_group SET battleHost='$GAME_IP';
  UPDATE ttf_ly_login.uw_server_info SET host='$GAME_IP', host2='$GAME_IP';" 2>/dev/null

# ---------- 3. 起服务 ----------
echo "== 起 PHP / nginx / 7 个 Node 进程 =="
mkdir -p /run/php
nohup php-fpm8.1 -F >/var/log/php-fpm.log 2>&1 &
nohup nginx -g 'daemon off;' >/var/log/nginx.log 2>&1 &
sleep 3

# s.sh 会连续起 7 个 node，每个都要重写 config/db.json，
# 间隔太短会互相覆盖导致空账号连库失败，这里改成逐个启动并等配置写完
mkdir -p /Server/startlog
start_node() { # $1 目录 $2 入口文件 $3 日志名
  ( cd "$1" && nohup node "$2" > "/Server/startlog/$3.log" 2>&1 & echo $! > "/Server/startlog/$3.pid" )
  sleep 6
  echo "started $3"
}
start_node /Server/uc mainApp.js mainApp
start_node /Server/uc versionApp.js versionApp
start_node /Server/uc viewApp.js viewApp
start_node /Server/s1 serverApp.js serverApp
start_node /Server/s1 logApp.js logApp
start_node /Server/s1/wserver cityserver.js cityserver
start_node /Server/s1/battleserver battleserver.js battleserver

sleep 5
echo "== 端口状态 =="
ss -lnt 2>/dev/null | grep -E ":$WEB_PORT|:9901|:9902|:9903|:10001|:20001" || true
echo "== 就绪：http://$GAME_IP:$WEB_PORT/ =="

# 前台常驻，同时把 Node 崩掉的情况暴露在日志里
tail -F /Server/startlog/*.log /var/log/mysqld.log 2>/dev/null
