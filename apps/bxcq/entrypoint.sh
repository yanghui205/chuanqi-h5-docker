#!/bin/bash
# 复古冰雪传奇 H5 容器入口
set -u
GAME_IP="${GAME_IP:-127.0.0.1}"
WEB_PORT="${WEB_PORT:-8080}"
DBPASS="123456"
DBPORT="${DBPORT:-3308}"     # 四套同机共存，数据库端口错开
echo "== 复古冰雪传奇 GAME_IP=$GAME_IP WEB_PORT=$WEB_PORT DBPORT=$DBPORT =="

# ---------- 1. 数据库 ----------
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
  # actor_c1002 没有独立 sql，复用 actor_c1001 的结构
  for db in actor_c1001 actor_cross1 log_s1 mmo_account bx_web zgame_amdb zgame_command zgame_name actor_c1002; do
    mysql --port=$DBPORT --protocol=TCP -uroot -p$DBPASS -e "CREATE DATABASE IF NOT EXISTS \`$db\` DEFAULT CHARACTER SET utf8;" 2>/dev/null
    src="/www/backup/database/$db.sql"
    [ "$db" = "actor_c1002" ] && src="/www/backup/database/actor_c1001.sql"
    [ -f "$src" ] && mysql --port=$DBPORT --protocol=TCP -uroot -p$DBPASS "$db" < "$src" 2>/dev/null && echo "导入 $db OK"
  done
  touch /var/lib/mysql/.game_ready
fi

if [ -f /usr/lib64/libmysqlclient.so.16 ]; then
  grep -q '/usr/lib64' /etc/ld.so.conf.d/lib64.conf 2>/dev/null || echo /usr/lib64 > /etc/ld.so.conf.d/lib64.conf
  ldconfig
fi

# ---------- 2. 权限 ----------
# 源码自带 .user.ini 会设 open_basedir，把兼容层挡在外面导致接口 500
find /www -name ".user.ini" -delete 2>/dev/null || true
chmod 644 /www/shim.php
if [ ! -f /var/lib/mysql/.perm_done ]; then chmod -R a+rX /www; touch /var/lib/mysql/.perm_done; fi
find /data -type d -name log -exec chmod -R a+rwX {} \; 2>/dev/null || true

# ---------- 3. 地址 ----------
echo "== 校正地址 -> $GAME_IP:$WEB_PORT =="
grep -rl "101\.43\.145\.211" /www/wwwroot /data --include=*.php --include=*.js --include=*.html --include=*.txt --include=*.json 2>/dev/null \
 | while read -r f; do
     sed -i "s/101\.43\.145\.211/$GAME_IP/g" "$f"
     # 站点原本跑在 80，这里换到 WEB_PORT
     sed -i -E "s@http://$GAME_IP/(GetServerList|notice)@http://$GAME_IP:$WEB_PORT/\1@g" "$f"
   done
sed -i "s/listen 8080 default_server;/listen $WEB_PORT default_server;/" /etc/nginx/sites-available/bxcq.conf

# 数据库端口同步到服务端配置与站点
if [ "$DBPORT" != "3306" ]; then
  find /data -name "*.txt" -exec sed -i "s/Port = 3306/Port = $DBPORT/g" {} \; 2>/dev/null
  echo "mysqli.default_port = $DBPORT" > /etc/php/8.1/fpm/conf.d/98-dbport.ini
  grep -rl "mysql:host=127.0.0.1;dbname\|mysql:host=localhost;dbname" /www/wwwroot --include=*.php 2>/dev/null | while read -r f; do
    sed -i "s/mysql:host=127.0.0.1;dbname/mysql:host=127.0.0.1;port=$DBPORT;dbname/g; s/mysql:host=localhost;dbname/mysql:host=127.0.0.1;port=$DBPORT;dbname/g" "$f"
  done
fi

# ---------- 4. 起服务 ----------
mkdir -p /run/php
nohup php-fpm8.1 -F >/var/log/php-fpm.log 2>&1 &
nohup nginx -g 'daemon off;' >/var/log/nginx.log 2>&1 &
sleep 3

echo "== 启动 build（AM/Back/Logger/Name/Session）=="
cd /data/build && bash run.sh > /data/build/start.out 2>&1
sleep 8
echo "== 启动 Debug（DBServer/Gateway/LogicServer）=="
cd /data/Debug && bash run.sh > /data/Debug/start.out 2>&1
sleep 8

echo "== 端口 =="
ss -lnt 2>/dev/null | grep -E ":$WEB_PORT|:1001|:1002|:35000|:32102" || true
echo "== 就绪：http://$GAME_IP:$WEB_PORT/ =="
tail -F /data/build/start.out /data/Debug/start.out /var/log/mysqld.log 2>/dev/null
