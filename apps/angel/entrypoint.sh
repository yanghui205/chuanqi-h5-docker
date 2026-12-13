#!/bin/bash
# 大天使之剑 H5 容器入口
set -u
GAME_IP="${GAME_IP:-127.0.0.1}"
WEB_PORT="${WEB_PORT:-81}"
DBPASS="0987abc123"
DBPORT="${DBPORT:-3307}"     # 四套同机共存，数据库端口错开
echo "== 大天使之剑 GAME_IP=$GAME_IP WEB_PORT=$WEB_PORT DBPORT=$DBPORT =="

# ---------- 1. 数据库 ----------
if [ ! -d /var/lib/mysql/mysql ]; then
  mariadb-install-db --user=mysql --datadir=/var/lib/mysql >/dev/null 2>&1
fi
mkdir -p /run/mysqld && chown mysql:mysql /run/mysqld
nohup mariadbd --user=mysql --port=$DBPORT >/var/log/mysqld.log 2>&1 &
# 全新库尚未设密码，只能走 socket；已初始化过的库要走 TCP 带密码，两种都试
for i in $(seq 1 90); do
  mysqladmin --protocol=socket -uroot ping >/dev/null 2>&1 && break
  mysqladmin --port=$DBPORT --protocol=TCP -uroot -p$DBPASS ping >/dev/null 2>&1 && break
  sleep 1
done

if [ ! -f /var/lib/mysql/.game_ready ]; then
  # 初始化走 socket，避开匿名账号 ''@localhost 抢先匹配
  mysql --protocol=socket -uroot <<SQL
DELETE FROM mysql.user WHERE User NOT IN ('root','mariadb.sys','mysql');
ALTER USER 'root'@'localhost' IDENTIFIED VIA mysql_native_password USING PASSWORD('$DBPASS');
CREATE USER IF NOT EXISTS 'root'@'127.0.0.1' IDENTIFIED BY '$DBPASS';
GRANT ALL PRIVILEGES ON *.* TO 'root'@'127.0.0.1' WITH GRANT OPTION;
CREATE USER IF NOT EXISTS 'root'@'%' IDENTIFIED BY '$DBPASS';
GRANT ALL PRIVILEGES ON *.* TO 'root'@'%' WITH GRANT OPTION;
FLUSH PRIVILEGES;
SQL
  for db in actor h5 globaldata_bt; do
    mysql --port=$DBPORT --protocol=TCP -uroot -p$DBPASS -e "CREATE DATABASE IF NOT EXISTS \`$db\` DEFAULT CHARACTER SET utf8;" 2>/dev/null
  done
  mysql --port=$DBPORT --protocol=TCP -uroot -p$DBPASS actor < /sql/actor.sql 2>/dev/null && echo "导入 actor OK"
  mysql --port=$DBPORT --protocol=TCP -uroot -p$DBPASS h5    < /sql/h5.sql    2>/dev/null && echo "导入 h5 OK"
  touch /var/lib/mysql/.game_ready
fi

# ldconfig 在 Dockerfile 里做过；这里兜一层，防止卷覆盖
if [ -f /usr/lib64/libmysqlclient.so.16 ]; then
  grep -q '/usr/lib64' /etc/ld.so.conf.d/lib64.conf 2>/dev/null || echo /usr/lib64 > /etc/ld.so.conf.d/lib64.conf
  ldconfig
fi

# ---------- 2. 权限 ----------
find /www -name ".user.ini" -delete 2>/dev/null || true
chmod 644 /www/shim.php
if [ ! -f /var/lib/mysql/.perm_done ]; then chmod -R a+rX /www; touch /var/lib/mysql/.perm_done; fi
chmod -R a+rwX /data/log /data/gameworld/runtime 2>/dev/null || true

# ---------- 3. 地址 ----------
echo "== 校正地址 -> $GAME_IP:$WEB_PORT =="
grep -rl "39\.105\.134\.68" /www /data --include=*.php --include=*.js --include=*.json --include=*.txt --include=*.html 2>/dev/null \
  | while read -r f; do sed -i "s/39\.105\.134\.68/$GAME_IP/g; s@:81/@:$WEB_PORT/@g" "$f"; done
# 客户端连的网关地址
sed -i -E "s/\"主干\|3\|[0-9.]+:9007\"/\"主干|3|$GAME_IP:9007\"/" /www/wwwroot/angel/login_bt.json
# GameWorld 里 GlobalSQL 默认指向 1.1.1.1，改回本机
sed -i 's/Host = "1\.1\.1\.1"/Host = "127.0.0.1"/' /data/gameworld/GameWorld.txt
# 站点端口
sed -i "s/listen 81 default_server;/listen $WEB_PORT default_server;/" /etc/nginx/sites-available/angel.conf

# 数据库端口不是默认值时，同步到服务端配置、PHP ini 与站点 DSN
if [ "$DBPORT" != "3306" ]; then
  sed -i "s/Port = 3306/Port = $DBPORT/g" /data/dbserver/DBServer.txt /data/gameworld/GameWorld.txt
  echo "mysqli.default_port = $DBPORT" > /etc/php/8.1/fpm/conf.d/98-dbport.ini
  echo "mysqli.default_port = $DBPORT" > /etc/php/8.1/cli/conf.d/98-dbport.ini
  grep -rl "mysql:host=127.0.0.1;dbname" /www/wwwroot/angel --include=*.php 2>/dev/null | while read -r f; do
    sed -i "s/mysql:host=127.0.0.1;dbname/mysql:host=127.0.0.1;port=$DBPORT;dbname/g" "$f"
  done
fi

# ---------- 4. 起服务 ----------
mkdir -p /run/php
nohup php-fpm8.1 -F >/var/log/php-fpm.log 2>&1 &
nohup nginx -g 'daemon off;' >/var/log/nginx.log 2>&1 &
sleep 3

cd /data
DB=$(ls dbserver | grep -E "dbserver_[0-9]+_[0-9]+")
GW=$(ls gameworld | grep -E "gameworld_[0-9]+_[0-9]+")
LG=$(ls loggerserver | grep -E "loggerserver_[0-9]+_[0-9]+")
GT=$(ls gateway | grep -E "gateway_.*[0-9]$")
echo "== 启动 dbserver / gameworld / loggerserver / gateway =="
(cd /data/dbserver    && nohup ./$DB > /data/log/dbserver.out    2>&1 &) ; sleep 6
(cd /data/gameworld   && nohup ./$GW > /data/log/gameworld.out   2>&1 &) ; sleep 8
(cd /data/loggerserver&& nohup ./$LG > /data/log/logger.out      2>&1 &) ; sleep 3
(cd /data/gateway     && nohup ./$GT > /data/log/gateway.out     2>&1 &) ; sleep 3

echo "== 端口 =="
ss -lnt 2>/dev/null | grep -E ":$WEB_PORT|:5007|:6007|:7007|:9007" || true
echo "== 就绪：http://$GAME_IP:$WEB_PORT/ =="
tail -F /data/log/*.out /var/log/mysqld.log 2>/dev/null
