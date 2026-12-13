#!/bin/bash
# 公共函数库，被其它脚本 source

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APPS_DIR="$ROOT/apps"
STATE_DIR="${STATE_DIR:-$ROOT/.state}"
mkdir -p "$STATE_DIR"

# 载入配置：优先环境变量，其次 .env 文件
if [ -f "$ROOT/.env" ]; then
  set -a
  # shellcheck disable=SC1091
  . "$ROOT/.env"
  set +a
fi

GAME_IP="${GAME_IP:-127.0.0.1}"
DATA_DIR="${DATA_DIR:-$HOME/game-data}"
IMAGE_TAG="${IMAGE_TAG:-1.0}"

ALL_APPS="fyqst angel bxcq jz"

if [ -t 1 ]; then
  C_RED=$'\033[31m'; C_GRN=$'\033[32m'; C_YEL=$'\033[33m'; C_CYA=$'\033[36m'; C_RST=$'\033[0m'
else
  C_RED=''; C_GRN=''; C_YEL=''; C_CYA=''; C_RST=''
fi

info() { printf '%s==>%s %s\n' "$C_CYA" "$C_RST" "$*"; }
ok()   { printf '%s  ok%s %s\n' "$C_GRN" "$C_RST" "$*"; }
warn() { printf '%s warn%s %s\n' "$C_YEL" "$C_RST" "$*"; }
die()  { printf '%s err%s  %s\n' "$C_RED" "$C_RST" "$*" >&2; exit 1; }

# 网页端口 / 数据库端口，与各 app 的 entrypoint 默认值保持一致
app_web_port() {
  case "$1" in
    fyqst) echo 8888 ;;
    angel) echo 81 ;;
    bxcq)  echo 8080 ;;
    jz)    echo 88 ;;
  esac
}
app_db_port() {
  case "$1" in
    fyqst) echo 3306 ;;
    angel) echo 3307 ;;
    bxcq)  echo 3308 ;;
    jz)    echo 3309 ;;
  esac
}

# 校验 app 名，未指定则展开全部
resolve_apps() {
  if [ $# -eq 0 ] || [ "$1" = "all" ]; then
    echo "$ALL_APPS"
    return
  fi
  for a in "$@"; do
    case "$a" in
      fyqst|angel|bxcq|jz) echo "$a" ;;
      *) die "未知项目：$a（可选：$ALL_APPS all）" ;;
    esac
  done
}

docker_cmd() {
  if docker info >/dev/null 2>&1; then
    docker "$@"
  else
    sudo docker "$@"
  fi
}
