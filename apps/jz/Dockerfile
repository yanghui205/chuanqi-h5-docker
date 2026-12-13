# 九州八荒录 H5 一体化镜像
# 技术栈：Node 10.16.3 + Redis + MySQL + PHP（主要是 mysqli，老后台少量 mysql_* 由兼容层兜住）
FROM ubuntu:22.04

ENV DEBIAN_FRONTEND=noninteractive TZ=Asia/Shanghai PATH=/opt/node-v10.16.3-linux-x64/bin:$PATH

RUN sed -i 's@//.*archive.ubuntu.com@//mirrors.aliyun.com@g; s@//security.ubuntu.com@//mirrors.aliyun.com@g' /etc/apt/sources.list \
 && apt-get update \
 && apt-get install -y --no-install-recommends \
      mariadb-server redis-server nginx php8.1-fpm php8.1-mysql php8.1-redis php8.1-curl php8.1-mbstring \
      ca-certificates tzdata procps iproute2 xz-utils \
 && rm -rf /var/lib/apt/lists/* /var/lib/mysql/*

RUN curl -fsSL -o /tmp/node10.tar.xz https://registry.npmmirror.com/-/binary/node/v10.16.3/node-v10.16.3-linux-x64.tar.xz \
 && tar -xJf /tmp/node10.tar.xz -C /opt && rm -f /tmp/node10.tar.xz && node -v

COPY home /home
COPY shim.php /www/shim.php

RUN echo "auto_prepend_file = /www/shim.php" > /etc/php/8.1/fpm/conf.d/99-shim.ini \
 && printf '[mysqld]\nlower_case_table_names=1\nskip-name-resolve\nsql_mode=NO_ENGINE_SUBSTITUTION\n' > /etc/mysql/mariadb.conf.d/99-game.cnf

COPY nginx.conf /etc/nginx/sites-available/jz.conf
RUN ln -sf /etc/nginx/sites-available/jz.conf /etc/nginx/sites-enabled/jz.conf \
 && rm -f /etc/nginx/sites-enabled/default

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

# 88 网页 / 89 后台 / 8010 客户端 / 8011-8015 内部 / 6379 redis（81 让给大天使，勿占用）
EXPOSE 88 89 8010 8011 8012 8013 8014 8015 6379

ENTRYPOINT ["/entrypoint.sh"]
