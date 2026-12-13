#!/bin/bash
# 传奇 H5 四套服务端 · 一键部署
#
#   ./deploy.sh                 等价于 ./deploy.sh all
#   ./deploy.sh fyqst           只处理一套
#   ./deploy.sh check           只做环境检查
#   ./deploy.sh stop|status|logs
#
# 完整流程 = 检查环境 → 拉源码 → 构建镜像 → 起容器
set -eu
# shellcheck disable=SC1091
. "$(dirname "$0")/scripts/lib.sh"

usage() {
  cat <<'TXT'
用法：./deploy.sh [命令] [项目...]

命令：
  all       检查 + 拉源码 + 构建 + 启动（默认）
  check     只检查环境
  fetch     只拉源码
  build     只构建镜像
  run       只启动容器
  stop      停止并删除容器（数据库卷保留）
  status    看状态
  logs      看日志
  clean     清掉构建用的源码副本和下载缓存（镜像/容器/数据不动）

项目：fyqst angel bxcq jz（省略或写 all 表示全部）

环境变量（也可写进 .env）：
  GAME_IP    客户端访问地址，默认 127.0.0.1
  DATA_DIR   数据库落盘目录，默认 ~/game-data
  LOCAL_SRC  本地已有源码目录（有的话跳过下载）
  REL_BASE   源码包下载地址，默认本仓库 Release
  WEBDAV_USER / WEBDAV_PASS  123 网盘（仅备用兜底，不配也行）
TXT
}

check_env() {
  info "环境检查"

  command -v docker >/dev/null 2>&1 || die "没装 docker，先装：curl -fsSL https://get.docker.com | sh"
  docker info >/dev/null 2>&1 || warn "当前用户不在 docker 组，后续命令会自动加 sudo"
  ok "docker $(docker --version | awk '{print $3}' | tr -d ,)"

  local v; v="$(docker version --format '{{.Server.Version}}' 2>/dev/null || true)"
  ok "daemon 在线，版本 ${v:-未知}"

  for c in curl unzip; do
    command -v "$c" >/dev/null 2>&1 && ok "$c 可用" || die "缺 $c：apt install -y $c"
  done

  local free_g; free_g="$(df -BG --output=avail / | tail -1 | tr -dc '0-9')"
  [ "${free_g:-0}" -ge 30 ] && ok "磁盘剩余 ${free_g}G" \
    || warn "磁盘只剩 ${free_g}G，四套镜像 + 数据库大概要 30G 以上"

  local mem_m; mem_m="$(awk '/MemTotal/{print int($2/1024)}' /proc/meminfo)"
  [ "$mem_m" -ge 3500 ] && ok "内存 ${mem_m}M" \
    || warn "内存只有 ${mem_m}M，建议一次只跑一到两套"

  if [ "${LOCAL_SRC:-}" != "" ]; then
    ok "使用本地源码：$LOCAL_SRC"
  else
    ok "源码默认从 Release 拉取：${REL_BASE:-https://github.com/yanghui205/chuanqi-h5-docker/releases/download/src-v1}"
  fi

  echo
  info "为本机生成的访问地址：http://$GAME_IP:<端口>"
  for app in $ALL_APPS; do
    printf '  %-8s %-6s http://%s:%s/\n' "$app" "$(app_web_port "$app")" "$GAME_IP" "$(app_web_port "$app")"
  done
}

cmd="${1:-all}"; shift || true

case "$cmd" in
  -h|--help|help) usage; exit 0 ;;
  check) check_env ;;
  fetch) "$ROOT/scripts/fetch-source.sh" "$@" ;;
  build) "$ROOT/scripts/build.sh" "$@" ;;
  run)   "$ROOT/scripts/run.sh" "$@" ;;
  stop)  "$ROOT/scripts/stop.sh" "$@" ;;
  status) "$ROOT/scripts/status.sh" "$@" ;;
  logs)  "$ROOT/scripts/logs.sh" "$@" ;;
  clean) "$ROOT/scripts/clean.sh" "$@" ;;
  all|fyqst|angel|bxcq|jz)
    check_env
    echo
    "$ROOT/scripts/fetch-source.sh" "$cmd" "$@"
    echo
    "$ROOT/scripts/build.sh" "$cmd" "$@"
    echo
    "$ROOT/scripts/run.sh" "$cmd" "$@"
    echo
    info "全部完成。等 1–3 分钟建库导数据，然后访问上面的地址。"
    info "看进度： ./deploy.sh logs"
    info "回收磁盘： ./deploy.sh clean --all --build-cache（源码副本和缓存能腾出十几个 G，镜像不受影响）"
    ;;
  *) usage; die "未知命令：$cmd" ;;
esac