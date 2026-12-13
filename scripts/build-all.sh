#!/bin/bash
# 构建四套镜像。用法：./build-all.sh [fyqst|angel|bxcq|jz|all]
set -eu
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
build() { echo "== 构建 $1 =="; docker build -t "$1-h5:1.0" "$ROOT/$1"; }
case "${1:-all}" in
  all) for p in fyqst angel bxcq jz; do build "$p"; done ;;
  *)   build "$1" ;;
esac
docker images --filter 'reference=*-h5:1.0' --format '{{.Repository}}:{{.Tag}}  {{.Size}}'
