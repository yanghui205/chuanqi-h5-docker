#!/bin/bash
# 看容器日志。用法：./scripts/logs.sh [fyqst|angel|bxcq|jz]，不带参数看全部
set -eu
# shellcheck disable=SC1091
. "$(dirname "$0")/lib.sh"

apps="$(resolve_apps "$@")"
for app in $apps; do
  echo "===== $app ====="
  docker_cmd logs --tail 25 "$app" 2>&1 | grep -vE "\[Note\]|\[Warning\]" || true
done
