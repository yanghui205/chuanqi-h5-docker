#!/bin/bash
# 清掉构建用的源码副本和下载缓存，回收磁盘。
# 镜像、运行中的容器、数据库卷都不动，删完照样能玩。
#
#   ./scripts/clean.sh                 清 apps/* 里的源码副本 + 解压中间产物
#   ./scripts/clean.sh fyqst           只清一套
#   ./scripts/clean.sh --all           连 .state/src 里的源码包缓存一起清（下次要重新拉）
#   ./scripts/clean.sh --build-cache   顺手清 docker 构建缓存（通常能回收十几 G）
set -eu
# shellcheck disable=SC1091
. "$(dirname "$0")/lib.sh"

WANT_ALL=0
WANT_BUILD_CACHE=0
APPS_ARGS=()
for a in "$@"; do
  case "$a" in
    --all|-a)         WANT_ALL=1 ;;
    --build-cache|-b) WANT_BUILD_CACHE=1 ;;
    -h|--help)        sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *)                APPS_ARGS+=("$a") ;;
  esac
done

before="$(du -sh "$ROOT" 2>/dev/null | cut -f1)"
info "清理前本目录占用：$before"

# 构建上下文里的源码副本：构建完镜像就用不上了
rm_path() {
  [ -e "$1" ] || return 0
  local sz; sz="$(du -sh "$1" 2>/dev/null | cut -f1)"
  if rm -rf "$1" 2>/dev/null; then
    ok "删掉 ${1#"$ROOT"/}（$sz）"
  else
    warn "删不掉 ${1#"$ROOT"/}，属主可能是 root：sudo rm -rf \"$1\""
  fi
}

for app in $(resolve_apps ${APPS_ARGS[@]+"${APPS_ARGS[@]}"}); do
  # bxcq 的 www 站点 1.1G、jz 的 home、fyqst 的 Server... 名字各不一样，逐个试
  for d in Server www data home sql; do
    rm_path "$APPS_DIR/$app/$d"
  done
done

# 解压中间产物：一定会白占空间
rm_path "$STATE_DIR/work"

# 源码包缓存（整包 5.4G）：默认留着省下次下载，--all 才清
if [ "$WANT_ALL" -eq 1 ]; then
  rm_path "$STATE_DIR/src"
else
  [ -d "$STATE_DIR/src" ] && info "源码包缓存保留在 .state/src（$(du -sh "$STATE_DIR/src" | cut -f1)），加 --all 可一并清掉"
fi

if [ "$WANT_BUILD_CACHE" -eq 1 ]; then
  info "清理 docker 构建缓存 ..."
  docker_cmd builder prune -af >/dev/null 2>&1 && ok "构建缓存已清" || warn "构建缓存清理失败，忽略"
fi

after="$(du -sh "$ROOT" 2>/dev/null | cut -f1)"
info "清理后本目录占用：$after"
ok "镜像和容器没动，游戏照常访问"