#!/bin/bash
# 把源码铺进 apps/<名字>/ 作为构建上下文。
#
# 支持四种来源，按顺序尝试（谁先命中用谁）：
#   1. LOCAL_SRC   本地已有源码目录，里面放 <名字>.zip 或已解压的同名目录
#   2. SRC_CACHE   已下载过的 zip 缓存（默认 .state/src）
#   3. GitHub Release  公开直链，无需账号，自动处理分卷与 sha256 校验（默认来源）
#   4. 123 网盘 WebDAV（备用，需 WEBDAV_USER / WEBDAV_PASS）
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
# 源码包放在本仓库的 Release 里，公开仓库匿名可下，不需要任何账号
REL_BASE="${REL_BASE:-https://github.com/yanghui205/chuanqi-h5-docker/releases/download/src-v1}"
SHA_FILE="$(cd "$(dirname "$0")" && pwd)/source-sha256.txt"

# 网盘目录名与本地 zip 文件名（中文，跟网盘里原始命名一致）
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
# Release 附件名（全 ASCII，避免 URL 编码问题）
asset_name() {
  case "$1" in
    fyqst) echo "fyqst.zip" ;;
    angel) echo "angel.zip" ;;
    bxcq)  echo "bxcq.zip" ;;
    jz)    echo "jz.zip" ;;
  esac
}

sha_expect() {
  awk -v n="$1" '$1==n {print $2; exit}' "$SHA_FILE" 2>/dev/null || true
}

verify_sha() {
  local target="$1" name="$2" expect got
  expect="$(sha_expect "$name")"
  [ -n "$expect" ] || { warn "scripts/source-sha256.txt 里没有 $name，跳过校验"; return 0; }
  info "校验 sha256 ..."
  got="$(sha256sum "$target" | awk '{print $1}')"
  if [ "$got" != "$expect" ]; then
    die "校验失败：$(basename "$target") sha256=$got，期望 $expect。包不完整或版本不对，删掉后重拉。"
  fi
  ok "sha256 校验通过"
}

# 从 GitHub Release 下载：先试整包，404 或失败就按 part-aa/ab/... 分卷拉下来合并
download_from_release() {
  local name="$1" target="$2" zf s p
  local -a parts=()
  zf="$(asset_name "$name")"

  info "从 Release 下载 $zf"
  if curl -fL --retry 2 --connect-timeout 15 --progress-bar -o "$target" "$REL_BASE/$zf" 2>/dev/null && [ -s "$target" ]; then
    ok "下载完成（$(du -h "$target" | cut -f1)）"
    return 0
  fi
  rm -f "$target"

  for s in aa ab ac ad ae af ag ah; do
    p="$target.part-$s"
    if curl -fL --retry 2 --connect-timeout 15 --progress-bar -o "$p" "$REL_BASE/$zf.part-$s" 2>/dev/null && [ -s "$p" ]; then
      parts+=("$p")
    else
      rm -f "$p"
      break
    fi
  done
  [ ${#parts[@]} -gt 0 ] || return 1

  info "合并 ${#parts[@]} 个分卷 ..."
  if cat "${parts[@]}" > "$target"; then
    rm -f "${parts[@]}"
    ok "分卷合并完成（$(du -h "$target" | cut -f1)）"
    return 0
  fi
  rm -f "$target" "${parts[@]}"
  return 1
}

# 从本地目录、缓存、Release、网盘里找 zip
ensure_zip() {
  local name="$1" zf cn target
  zf="$(asset_name "$name")"
  cn="$(zip_name "$name")"
  target="$CACHE/$zf"

  if [ -n "${LOCAL_SRC:-}" ] && [ -f "$LOCAL_SRC/$cn" ]; then
    info "使用本地源码 $LOCAL_SRC/$cn"
    echo "$LOCAL_SRC/$cn"; return
  fi
  if [ -n "${LOCAL_SRC:-}" ] && [ -f "$LOCAL_SRC/$zf" ]; then
    info "使用本地源码 $LOCAL_SRC/$zf"
    echo "$LOCAL_SRC/$zf"; return
  fi
  if [ -f "$target" ]; then
    ok "命中缓存 $zf"; verify_sha "$target" "$name"; echo "$target"; return
  fi
  if [ -f "$CACHE/$cn" ]; then
    ok "命中旧缓存 $cn"; echo "$CACHE/$cn"; return
  fi
  # 本地目录里可能已经是解压好的
  if [ -n "${LOCAL_SRC:-}" ] && [ -d "$LOCAL_SRC/$name" ]; then
    info "使用本地已解压目录 $LOCAL_SRC/$name"
    echo "$LOCAL_SRC/$name"; return
  fi

  if download_from_release "$name" "$target"; then
    verify_sha "$target" "$name"
    echo "$target"; return
  fi
  rm -f "$target"

  # 网盘兜底
  if [ -n "${WEBDAV_USER:-}" ] && [ -n "${WEBDAV_PASS:-}" ]; then
    local url="$DAV_BASE/$(dav_dir "$name")/$cn"
    info "Release 取不到，改从网盘下载 $cn（$(dav_dir "$name")）"
    # 网盘 GET 会 302，必须 -L
    curl -fL --retry 3 --progress-bar -u "$WEBDAV_USER:$WEBDAV_PASS" -o "$target" "$url" \
      || die "下载失败：$url"
    verify_sha "$target" "$name"
    echo "$target"; return
  fi

  die "拉不到 $name 源码：Release（$REL_BASE）失败，也没配 WEBDAV_USER / WEBDAV_PASS。可设 LOCAL_SRC 指向本地源码目录。"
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
