#!/bin/bash
# 停止并删除容器（数据卷保留）。用法：./scripts/stop.sh [all|fyqst ...]
set -eu
# shellcheck disable=SC1091
. "$(dirname "$0")/lib.sh"

for app in $(resolve_apps "$@"); do
  docker_cmd rm -f "$app" >/dev/null 2>&1 && ok "$app 已停止" || warn "$app 本来就没在跑"
done
