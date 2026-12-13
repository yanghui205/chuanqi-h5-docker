#!/bin/bash
# 启动容器。GAME_IP 决定客户端看到的地址：
#   同机浏览器试玩 -> 127.0.0.1；手机/局域网其它设备 -> 本机局域网 IP；公网 -> 公网 IP
# 用法：GAME_IP=192.168.1.43 ./run-all.sh [fyqst|angel|bxcq|jz|all]
set -eu
GAME_IP="${GAME_IP:-127.0.0.1}"
DATA="${DATA:-$HOME/game-data}"
mkdir -p "$DATA"

run() { # name webport
  docker rm -f "$1" >/dev/null 2>&1 || true
  docker run -d --name "$1" --restart unless-stopped --network host \
    -e GAME_IP="$GAME_IP" -e WEB_PORT="$2" \
    -v "$DATA/$1-mysql:/var/lib/mysql" \
    "$1-h5:1.0" >/dev/null
  echo "$1 已启动 -> http://$GAME_IP:$2/"
}

case "${1:-all}" in
  fyqst) run fyqst 8888 ;;
  angel) run angel 81 ;;
  bxcq)  run bxcq 8080 ;;
  jz)    run jz 88 ;;
  all)   run fyqst 8888; run angel 81; run bxcq 8080; run jz 88 ;;
  *) echo "未知目标：$1"; exit 1 ;;
esac
