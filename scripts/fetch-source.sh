#!/bin/bash
# 从 123 网盘 WebDAV 拉取四套源码并解压到各自的构建上下文
# 用法：WEBDAV_USER=账号 WEBDAV_PASS=应用密码 ./fetch-source.sh [fyqst|angel|bxcq|jz|all]
set -eu
: "${WEBDAV_USER:?请设置 WEBDAV_USER（123 网盘账号）}"
: "${WEBDAV_PASS:?请设置 WEBDAV_PASS（123 网盘应用密码，不是登录密码）}"
DAV="https://webdav.123pan.cn/webdav/传奇"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="${WORK:-$ROOT/.src}"
mkdir -p "$WORK"

# GET 会 302，必须 -L
get() { curl -fL --retry 3 -u "$WEBDAV_USER:$WEBDAV_PASS" -o "$2" "$1"; }

fetch() { # $1=网盘目录 $2=zip名 $3=本地路径
  [ -f "$3" ] || get "$DAV/$1/$2" "$3"
}

unpack() { [ -d "$2" ] || { mkdir -p "$2"; unzip -q -O gb18030 "$1" -d "$2" 2>/dev/null || unzip -q "$1" -d "$2"; }; }

prepare_fyqst() {
  fetch "03_绯雨骑士团" "fyqst.zip" "$WORK/fyqst.zip"; unpack "$WORK/fyqst.zip" "$WORK/fyqst"
  local s; s="$(find "$WORK/fyqst" -maxdepth 4 -type d -name Server | head -1)"
  cp -a "$s" "$ROOT/fyqst/Server"
  cp -a "$(find "$WORK/fyqst" -maxdepth 4 -type d -name www | head -1)" "$ROOT/fyqst/www"
}

prepare_angel() {
  fetch "06_大天使之剑" "大天使之剑.zip" "$WORK/angel.zip"; unpack "$WORK/angel.zip" "$WORK/angel"
  # 外层里还套着 angel.zip / sql.zip
  local inner; inner="$(find "$WORK/angel" -maxdepth 2 -name 'angel.zip' | head -1)"
  [ -n "$inner" ] && unpack "$inner" "$WORK/angel/unpack"
  local sqlz; sqlz="$(find "$WORK/angel" -maxdepth 2 -name 'sql.zip' | head -1)"
  [ -n "$sqlz" ] && unpack "$sqlz" "$WORK/angel/sqlout"
  cp -a "$(find "$WORK/angel/unpack" -maxdepth 3 -type d -name data | head -1)" "$ROOT/angel/data"
  cp -a "$(find "$WORK/angel/unpack" -maxdepth 4 -type d -name www  | head -1)" "$ROOT/angel/www"
  mkdir -p "$ROOT/angel/sql"
  find "$WORK/angel/sqlout" -name '*.sql' -exec cp {} "$ROOT/angel/sql/" \;
  # CentOS 老二进制依赖的 MySQL 5.1 客户端库，源码包自带
  find "$WORK/angel" -name 'libmysqlclient.so.16' | head -1 | xargs -I{} cp {} "$ROOT/angel/libmysqlclient.so.16"
}

prepare_bxcq() {
  fetch "01_复古冰雪传奇H5" "bxcq.zip" "$WORK/bxcq.zip"; unpack "$WORK/bxcq.zip" "$WORK/bxcq"
  cp -a "$(find "$WORK/bxcq" -maxdepth 4 -type d -name data | head -1)" "$ROOT/bxcq/data"
  cp -a "$(find "$WORK/bxcq" -maxdepth 4 -type d -name www  | head -1)" "$ROOT/bxcq/www"
  cp "$ROOT/angel/libmysqlclient.so.16" "$ROOT/bxcq/libmysqlclient.so.16"
}

prepare_jz() {
  fetch "02_九州八荒录" "jz.zip" "$WORK/jz.zip"; unpack "$WORK/jz.zip" "$WORK/jz"
  cp -a "$(find "$WORK/jz" -maxdepth 4 -type d -name home | head -1)" "$ROOT/jz/home"
}

case "${1:-all}" in
  fyqst) prepare_fyqst ;;
  angel) prepare_angel ;;
  bxcq)  prepare_angel; prepare_bxcq ;;
  jz)    prepare_jz ;;
  all)   prepare_fyqst; prepare_angel; prepare_bxcq; prepare_jz ;;
  *) echo "未知目标：$1"; exit 1 ;;
esac
echo "源码就位。接着执行 scripts/build-all.sh"
