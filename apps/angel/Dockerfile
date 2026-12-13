# 大天使之剑 H5 一体化镜像
# 服务端是 CentOS 时代编译的 C++ 二进制，依赖 libmysqlclient.so.16（Ubuntu 22.04 已无此版本）
# 源码包自带该 so，放进 /usr/lib64 后还要写 ld.so.conf.d 才会被找到
FROM ubuntu:22.04

ENV DEBIAN_FRONTEND=noninteractive TZ=Asia/Shanghai

RUN sed -i 's@//.*archive.ubuntu.com@//mirrors.aliyun.com@g; s@//security.ubuntu.com@//mirrors.aliyun.com@g' /etc/apt/sources.list \
 && apt-get update \
 && apt-get install -y --no-install-recommends \
      mariadb-server nginx php8.1-fpm php8.1-mysql php8.1-curl \
      ca-certificates tzdata procps iproute2 bc libaio1 \
 && rm -rf /var/lib/apt/lists/* /var/lib/mysql/*

# 老二进制依赖的 MySQL 5.1 客户端库
COPY libmysqlclient.so.16 /usr/lib64/libmysqlclient.so.16
RUN echo /usr/lib64 > /etc/ld.so.conf.d/lib64.conf && ldconfig

# 源码：/data 服务端（启动脚本按 /data/<name> 解析），/www/wwwroot/angel 前端
COPY data /data
COPY www /www
COPY sql /sql
COPY shim.php /www/shim.php

RUN echo "auto_prepend_file = /www/shim.php" > /etc/php/8.1/fpm/conf.d/99-shim.ini \
 && printf '[mysqld]\nlower_case_table_names=1\nskip-name-resolve\nsql_mode=NO_ENGINE_SUBSTITUTION\n' > /etc/mysql/mariadb.conf.d/99-game.cnf

COPY nginx.conf /etc/nginx/sites-available/angel.conf
RUN ln -sf /etc/nginx/sites-available/angel.conf /etc/nginx/sites-enabled/angel.conf \
 && rm -f /etc/nginx/sites-enabled/default

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh && chmod -R a+rx /data

# 81 网页 / 5007 数据服 / 6007 网关内部 / 7007 日志 / 9007 客户端网关
EXPOSE 81 5007 6007 7007 9007 24002

ENTRYPOINT ["/entrypoint.sh"]
