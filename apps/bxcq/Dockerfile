# 复古冰雪传奇 H5 一体化镜像
# 服务端同样是 CentOS 时代的 C++ 二进制，依赖 libmysqlclient.so.16（包内没有，从大天使包借用）
FROM ubuntu:22.04

ENV DEBIAN_FRONTEND=noninteractive TZ=Asia/Shanghai

RUN sed -i 's@//.*archive.ubuntu.com@//mirrors.aliyun.com@g; s@//security.ubuntu.com@//mirrors.aliyun.com@g' /etc/apt/sources.list \
 && apt-get update \
 && apt-get install -y --no-install-recommends \
      mariadb-server nginx php8.1-fpm php8.1-mysql php8.1-curl \
      ca-certificates tzdata procps iproute2 bc libaio1 psmisc \
 && rm -rf /var/lib/apt/lists/* /var/lib/mysql/*

COPY libmysqlclient.so.16 /usr/lib64/libmysqlclient.so.16
RUN echo /usr/lib64 > /etc/ld.so.conf.d/lib64.conf && ldconfig

COPY data /data
COPY www /www
COPY shim.php /www/shim.php

RUN echo "auto_prepend_file = /www/shim.php" > /etc/php/8.1/fpm/conf.d/99-shim.ini \
 && printf '[mysqld]\nlower_case_table_names=1\nskip-name-resolve\nsql_mode=NO_ENGINE_SUBSTITUTION\n' > /etc/mysql/mariadb.conf.d/99-game.cnf

COPY nginx.conf /etc/nginx/sites-available/bxcq.conf
RUN ln -sf /etc/nginx/sites-available/bxcq.conf /etc/nginx/sites-enabled/bxcq.conf \
 && rm -f /etc/nginx/sites-enabled/default

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh && chmod -R a+rx /data

# 8080 网页 / 1001,1002 客户端网关 / 内部 23102 3xxxx 32102 31000
EXPOSE 8080 1001 1002 23102 31000 32102 34000 35000 36000

ENTRYPOINT ["/entrypoint.sh"]
