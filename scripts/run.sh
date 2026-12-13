#!/bin/bash
# 启动容器。GAME_IP 决定客户端看到的地址，见 README「GAME_IP 填什么」
# 用法：GAME_IP=192.168.1.43 ./scripts/run.sh [all|fyqst angel bxcq jz]
set -eu
# shellcheck disable=SC1091
. "$(dirname "$0")/lib.sh"

mkdir -p "$DATA_DIR"

for app in $(resolve_apps "$@"); do
  web="$(app_web_port "$app")"
  docker_cmd rm -f "$app" >/dev/null 2>&1 || true
  docker_cmd run -d --name "$app" \
    --restart unless-stopped \
    --network host \
    -e GAME_IP="$GAME_IP" \
    -e WEB_PORT="$web" \
    -v "$DATA_DIR/$app-mysql:/var/lib/mysql" \
    "$app-h5:$IMAGE_TAG" >/dev/null
  ok "$app 已启动 → http://$GAME_IP:$web/"
done

echo
info "首次启动要建库导数据，等 1–3 分钟再访问；看进度： ./scripts/logs.sh"
docker_cmd ps --filter 'name=fyqst' --filter 'name=angel' --filter 'name=bxcq' --filter 'name=jz' \
  --format 'table {{.Names}}\t{{.Status}}'
