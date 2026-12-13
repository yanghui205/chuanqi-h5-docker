# 绯雨骑士团 H5 一体化镜像（最小系统 + 只装必需组件）
# 基础镜像：ubuntu:22.04（Node 6.9.5 的 glibc 依赖、PHP 8.1、MariaDB 10.6 都在这个版本上实测通过）
FROM ubuntu:22.04

ENV DEBIAN_FRONTEND=noninteractive \
    TZ=Asia/Shanghai \
    PATH=/opt/node-v6.9.5-linux-x64/bin:$PATH

# 1) 系统层：只装跑这套必需的东西（换国内源，构建快 8 倍）
RUN sed -i 's@//.*archive.ubuntu.com@//mirrors.aliyun.com@g; s@//security.ubuntu.com@//mirrors.aliyun.com@g' /etc/apt/sources.list \
 && apt-get update \
 && apt-get install -y --no-install-recommends \
      mariadb-server nginx php8.1-fpm php8.1-mysql \
      curl xz-utils ca-certificates python3 tzdata \
 && rm -rf /var/lib/apt/lists/* /var/lib/mysql/*

# 2) Node 6.9.5（老引擎，必须这个版本；nodejs.org 直连只有几 KB/s，改国内镜像）
RUN curl -fsSL -o /tmp/node6.tar.xz https://registry.npmmirror.com/-/binary/node/v6.9.5/node-v6.9.5-linux-x64.tar.xz \
 && tar -xJf /tmp/node6.tar.xz -C /opt && rm -f /tmp/node6.tar.xz \
 && node -v

# 3) 服端按启动脚本的硬编码路径铺在 /Server，网页铺在 /www/wwwroot
COPY Server /Server
COPY www /www
COPY shim.php /www/shim.php

# 4) PHP8 补 mysql_* 兼容层（老站全是 mysql_connect 这类函数）
RUN echo "auto_prepend_file = /www/shim.php" > /etc/php/8.1/fpm/conf.d/99-shim.ini

# 5) 表名大小写不敏感（源码用 uw_guildBattle_record 这类驼峰表名，Linux 默认区分大小写）
RUN printf '[mysqld]\nlower_case_table_names=1\nskip-name-resolve\nsql_mode=NO_ENGINE_SUBSTITUTION\n' > /etc/mysql/mariadb.conf.d/99-game.cnf

# 6) nginx 站点
COPY game.nginx.conf /etc/nginx/sites-available/game.conf
RUN ln -sf /etc/nginx/sites-available/game.conf /etc/nginx/sites-enabled/game.conf \
 && rm -f /etc/nginx/sites-enabled/default

# 7) 给 versionApp / mainApp 打 CORS 补丁（H5 与接口不同端口，必须放开）
RUN python3 - <<'PY'
mw = ("app.use(function(req,res,next){res.setHeader('Access-Control-Allow-Origin','*');"
      "res.setHeader('Access-Control-Allow-Headers','*');"
      "res.setHeader('Access-Control-Allow-Methods','GET,POST,OPTIONS');"
      "if(req.method==='OPTIONS'){res.statusCode=200;return res.end('ok');}next();});\n")
for p, anchor in [('/Server/uc/versionApp.js', "app.get('/manifest'"),
                  ('/Server/uc/mainApp.js', 'app.use(route.route')]:
    s = open(p).read()
    if 'Access-Control-Allow-Origin' not in s:
        open(p, 'w').write(s.replace(anchor, mw + anchor, 1))
PY

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

# 游戏服端口：8888 网页 / 9901 主服 / 9902 版本 / 9903 视图 / 10001 城战 / 20001 游戏服 / 9001-9005 战斗服
EXPOSE 8888 9901 9902 9903 10001 20001 9001 9002 9003 9004 9005 7000

ENTRYPOINT ["/entrypoint.sh"]
