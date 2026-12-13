#!/bin/bash
# 把源码铺进 apps/<名字>/ 作为构建上下文。
#
# 支持三种来源，按顺序尝试（谁先命中用谁）：
#   1. LOCAL_SRC   本地已有源码目录，里面放 <名字>.zip 或已解压的同名目录
#   2. SRC_CACHE   已下载过的 zip 缓存（默认 .state/src）
#   3. 123 网盘 WebDAV（需要 WEBDAV_USER / WEBDAV_PASS）
#
# 用法：
#   ./scripts/fetch-source.sh                 # 全部
#   ./scripts/fetch-source.sh fyqst angel     # 指定
#   LOCAL_SRC=/data/src ./scripts/fetch-source.sh all
set -eu
# shellcheck disable=SC1091
. "$(dirname "$0")/lib.sh"

CACHE="${SRC_CACHE:-$STATE_DIR/src}"
mkdir -p "$CACHE"

DAV_BASE="${DAV_BASE:-https://webdav.123pan.cn/webdav/传奇}"

# 网盘目录名与 zip 文件名
dav_dir() {
  case "$1" in
    fyqst) echo "03_绯雨骑士团" ;;
    angel) echo "06_大天使之剑" ;;
    bxcq)  echo "01_复古冰雪传奇H5" ;;
    jz)    echo "02_九州八荒录" ;;
  esac
}
zip_name() {
  case "$1" in
    fyqst) echo "fyqst.zip" ;;
    angel) echo "大天使之剑.zip" ;;
    bxcq)  echo "bxcq.zip" ;;
    jz)    echo "jz.zip" ;;
  esac
}

# 从本地目录或缓存里找 zip；找不到再从网盘下
ensure_zip() {
  local name="$1" target="$CACHE/$(zip_name "$1")"

  if [ -n "${LOCAL_SRC:-}" ] && [ -f "$LOCAL_SRC/$(zip_name "$name")" ]; then
    info "使用本地源码 $LOCAL_SRC/$(zip_name "$name")"
    echo "$LOCAL_SRC/$(zip_name "$name")"; return
  fi
  if [ -f "$target" ]; then
    ok "命中缓存 $(basename "$target")"; echo "$target"; return
  fi

  # 本地目录里可能已经是解压好的
  if [ -n "${LOCAL_SRC:-}" ] && [ -d "$LOCAL_SRC/$name" ]; then
    info "使用本地已解压目录 $LOCAL_SRC/$name"
    echo "$LOCAL_SRC/$name"; return
  fi

  [ -n "${WEBDAV_USER:-}" ] && [ -n "${WEBDAV_PASS:-}" ] \
    || die "找不到 $name 的源码，也没配置 WEBDAV_USER / WEBDAV_PASS（见 .env.example）"

  local url="$DAV_BASE/$(dav_dir "$name")/$(zip_name "$name")"
  info "下载 $(zip_name "$name")（$(dav_dir "$name")）"
  # 网盘 GET 会 302，必须 -L
  curl -fL --retry 3 --progress-bar -u "$WEBDAV_USER:$WEBDAV_PASS" -o "$target" "$url" \
    || die "下载失败：$url"
  echo "$target"
}

# 解压 zip 到目录（GBK 文件名兼容）
unpack() {
  local zip="$1" out="$2"
  [ -d "$out" ] && return
  mkdir -p "$out"
  unzip -q -O gb18030 "$zip" -d "$out" 2>/dev/null || unzip -q "$zip" -d "$out"
}

# 在解压结果里找指定名字的目录（取最浅的一个）
find_dir() {
  find "$1" -maxdepth 4 -type d -name "$2" 2>/dev/null | head -1
}

need_dockerfile() {
  [ -f "$APPS_DIR/$1/Dockerfile" ] || die "$APPS_DIR/$1/Dockerfile 不存在"
}

fetch_fyqst() {
  need_dockerfile fyqst
  local src work; src="$(ensure_zip fyqst)"
  work="$CACHE/work/fyqst"
  if [ -d "$src" ]; then work="$src"; else unpack "$src" "$work"; fi

  local s w
  s="$(find_dir "$work" Server)"; w="$(find_dir "$work" www)"
  [ -n "$s" ] && [ -n "$w" ] || die "fyqst 源码结构不符：没找到 Server/ 或 www/"
  rm -rf "$APPS_DIR/fyqst/Server" "$APPS_DIR/fyqst/www"
  cp -a "$s" "$APPS_DIR/fyqst/Server"
  cp -a "$w" "$APPS_DIR/fyqst/www"
  ok "fyqst 源码就位（$(du -sh "$APPS_DIR/fyqst/Server" | cut -f1)）"
}

fetch_angel() {
  need_dockerfile angel
  local src work; src="$(ensure_zip angel)"
  work="$CACHE/work/angel"
  if [ -d "$src" ]; then work="$src"; else unpack "$src" "$work"; fi

  # 外层里还套着 angel.zip / sql.zip
  local inner sqlz
  inner="$(find "$work" -maxdepth 2 -name 'angel.zip' | head -1 || true)"
  [ -n "$inner" ] && unpack "$inner" "$work/unpack"
  sqlz="$(find "$work" -maxdepth 2 -name 'sql.zip' | head -1 || true)"
  [ -n "$sqlz" ] && unpack "$sqlz" "$work/sqlout"

  local base="$work"; [ -d "$work/unpack" ] && base="$work/unpack"
  local d w
  d="$(find_dir "$base" data)"; w="$(find_dir "$base" www)"
  [ -n "$d" ] && [ -n "$w" ] || die "angel 源码结构不符：没找到 data/ 或 www/"
  rm -rf "$APPS_DIR/angel/data" "$APPS_DIR/angel/www" "$APPS_DIR/angel/sql"
  cp -a "$d" "$APPS_DIR/angel/data"
  cp -a "$w" "$APPS_DIR/angel/www"
  mkdir -p "$APPS_DIR/angel/sql"
  find "$work/sqlout" -name '*.sql' -exec cp {} "$APPS_DIR/angel/sql/" \; 2>/dev/null || true
  [ -n "$(ls -A "$APPS_DIR/angel/sql" 2>/dev/null)" ] || warn "没找到 angel 的 sql，检查 sql.zip"

  # CentOS 时代二进制依赖的 MySQL 5.1 客户端库，大天使包内自带
  local so; so="$(find "$work" -name 'libmysqlclient.so.16' | head -1 || true)"
  [ -n "$so" ] && { cp "$so" "$APPS_DIR/angel/libmysqlclient.so.16"; ok "libmysqlclient.so.16 已提取"; }
  [ -n "$so" ] || warn "没找到 libmysqlclient.so.16，C++ 进程会起不来"
  ok "angel 源码就位"
}

fetch_bxcq() {
  need_dockerfile bxcq
  local src work; src="$(ensure_zip bxcq)"
  work="$CACHE/work/bxcq"
  if [ -d "$src" ]; then work="$src"; else unpack "$src" "$work"; fi

  local d w
  d="$(find_dir "$work" data)"; w="$(find_dir "$work" www)"
  [ -n "$d" ] && [ -n "$w" ] || die "bxcq 源码结构不符：没找到 data/ 或 www/"
  rm -rf "$APPS_DIR/bxcq/data" "$APPS_DIR/bxcq/www"
  cp -a "$d" "$APPS_DIR/bxcq/data"
  cp -a "$w" "$APPS_DIR/bxcq/www"

  # 冰雪包内没有 so，借用大天使的
  if [ ! -f "$APPS_DIR/bxcq/libmysqlclient.so.16" ]; then
    [ -f "$APPS_DIR/angel/libmysqlclient.so.16" ] || fetch_angel
    cp "$APPS_DIR/angel/libmysqlclient.so.16" "$APPS_DIR/bxcq/libmysqlclient.so.16"
  fi
  ok "bxcq 源码就位"
}

fetch_jz() {
  need_dockerfile jz
  local src work; src="$(ensure_zip jz)"
  work="$CACHE/work/jz"
  if [ -d "$src" ]; then work="$src"; else unpack "$src" "$work"; fi

  local h; h="$(find_dir "$work" home)"
  [ -n "$h" ] || die "jz 源码结构不符：没找到 home/"
  rm -rf "$APPS_DIR/jz/home"
  cp -a "$h" "$APPS_DIR/jz/home"
  ok "jz 源码就位"
}

for app in $(resolve_apps "$@"); do
  case "$app" in
    fyqst) fetch_fyqst ;;
    angel) fetch_angel ;;
    bxcq)  fetch_bxcq ;;
    jz)    fetch_jz ;;
  esac
done
ok "全部源码就位，接着执行 ./scripts/build.sh"
