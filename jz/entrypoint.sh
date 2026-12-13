#!/bin/bash
# 九州八荒录 H5 容器入口
set -u
export PATH=/opt/node-v10.16.3-linux-x64/bin:$PATH
GAME_IP="${GAME_IP:-127.0.0.1}"
WEB_PORT="${WEB_PORT:-88}"
ADMIN_PORT="${ADMIN_PORT:-89}"
DBPASS="pwd123456"
DBPORT="${DBPORT:-3309}"
echo "== 九州八荒录 GAME_IP=$GAME_IP WEB_PORT=$WEB_PORT ADMIN_PORT=$ADMIN_PORT =="

# ---------- 1. MySQL ----------
if [ ! -d /var/lib/mysql/mysql ]; then
  mariadb-install-db --user=mysql --datadir=/var/lib/mysql >/dev/null 2>&1
fi
mkdir -p /run/mysqld && chown mysql:mysql /run/mysqld
nohup mariadbd --user=mysql --port=$DBPORT >/var/log/mysqld.log 2>&1 &
for i in $(seq 1 90); do
  mysqladmin --protocol=socket -uroot ping >/dev/null 2>&1 && break
  mysqladmin --port=$DBPORT --protocol=TCP -uroot -p$DBPASS ping >/dev/null 2>&1 && break
  sleep 1
done

if [ ! -f /var/lib/mysql/.game_ready ]; then
  mysql --protocol=socket -uroot <<SQL
DELETE FROM mysql.user WHERE User NOT IN ('root','mariadb.sys','mysql');
ALTER USER 'root'@'localhost' IDENTIFIED VIA mysql_native_password USING PASSWORD('$DBPASS');
CREATE USER IF NOT EXISTS 'root'@'127.0.0.1' IDENTIFIED BY '$DBPASS';
GRANT ALL PRIVILEGES ON *.* TO 'root'@'127.0.0.1' WITH GRANT OPTION;
CREATE USER IF NOT EXISTS 'root'@'%' IDENTIFIED BY '$DBPASS';
GRANT ALL PRIVILEGES ON *.* TO 'root'@'%' WITH GRANT OPTION;
FLUSH PRIVILEGES;
SQL
  for db in backstage game_1 game_admin account; do
    mysql --port=$DBPORT --protocol=TCP -uroot -p$DBPASS -e "CREATE DATABASE IF NOT EXISTS \`$db\` DEFAULT CHARACTER SET utf8;" 2>/dev/null
    [ -f "/home/sql/$db.sql" ] && mysql --port=$DBPORT --protocol=TCP -uroot -p$DBPASS "$db" < "/home/sql/$db.sql" 2>/dev/null && echo "导入 $db OK"
  done
  # 后台库里的服务器地址与数据库口令
  mysql --port=$DBPORT --protocol=TCP -uroot -p$DBPASS backstage <<SQL 2>/dev/null
UPDATE ny_server_config SET ip='$GAME_IP', login_host='$GAME_IP',
  api_url='$GAME_IP:$ADMIN_PORT/single/index.php',
  domain='$GAME_IP:$WEB_PORT', mysql_passwd='$DBPASS';
SQL
  touch /var/lib/mysql/.game_ready
fi

# ---------- 2. Redis ----------
mkdir -p /var/lib/redis /var/log/redis
nohup redis-server --daemonize no --save "" --appendonly no --bind 127.0.0.1 --port 6379 >/var/log/redis.log 2>&1 &
sleep 2

# ---------- 3. 权限 ----------
# 源码自带的 .user.ini 会设 open_basedir，把兼容层挡在外面导致 PHP 500
find /www /home/web /home/admin_www -name ".user.ini" -delete 2>/dev/null || true
chmod 644 /www/shim.php
if [ ! -f /var/lib/mysql/.perm_done ]; then chmod -R a+rX /home/web /home/admin_www; touch /var/lib/mysql/.perm_done; fi
mkdir -p /home/server/publish/log && chmod -R a+rwX /home/server/publish/log 2>/dev/null || true

# ---------- 4. 地址 ----------
echo "== 校正地址 -> $GAME_IP =="
grep -rl "101\.43\.194\.154" /home/web /home/admin_www /home/server/publish/tool 2>/dev/null \
 | while read -r f; do sed -i "s/101\.43\.194\.154/$GAME_IP/g" "$f"; done
sed -i "s/'http:\/\/127\.0\.0\.1:89\/center'/'http:\/\/$GAME_IP:$ADMIN_PORT\/center'/" /home/web/config.php 2>/dev/null || true
sed -i "s/listen 88 default_server;/listen $WEB_PORT default_server;/; s/listen 89;/listen $ADMIN_PORT;/" /etc/nginx/sites-available/jz.conf

# 数据库端口同步到 Node 配置与站点
if [ "$DBPORT" != "3306" ]; then
  find /home/server /home/server1 -name "server.json" -exec sed -i "s/\"port\":3306/\"port\":$DBPORT/g" {} \; 2>/dev/null
  echo "mysqli.default_port = $DBPORT" > /etc/php/8.1/fpm/conf.d/98-dbport.ini
  sed -i "s/define('DBPORT',3306)/define('DBPORT',$DBPORT)/g" /home/web/config.php /home/admin_www/config.php 2>/dev/null
  mysql --port=$DBPORT --protocol=TCP -uroot -p$DBPASS backstage -e "UPDATE ny_server_config SET mysql_port=$DBPORT;" 2>/dev/null
fi

# ---------- 5. 起服务 ----------
mkdir -p /run/php
nohup php-fpm8.1 -F >/var/log/php-fpm.log 2>&1 &
nohup nginx -g 'daemon off;' >/var/log/nginx.log 2>&1 &
sleep 3

echo "== 启动游戏服（gate/db/map/logic/center）=="
cd /home/server/publish/tool && nohup node start.js > /home/server/publish/log/start.out 2>&1 &
sleep 20

echo "== 端口 =="
ss -lnt 2>/dev/null | grep -E ":$WEB_PORT|:$ADMIN_PORT|:8010|:6379" || true
echo "== 就绪：http://$GAME_IP:$WEB_PORT/  后台 http://$GAME_IP:$ADMIN_PORT/ =="
tail -F /home/server/publish/log/start.out /var/log/mysqld.log 2>/dev/null
