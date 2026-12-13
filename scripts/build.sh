#!/bin/bash
# 构建镜像。用法：./scripts/build.sh [all|fyqst angel bxcq jz]
set -eu
# shellcheck disable=SC1091
. "$(dirname "$0")/lib.sh"

for app in $(resolve_apps "$@"); do
  ctx="$APPS_DIR/$app"
  [ -f "$ctx/Dockerfile" ] || die "$app 缺 Dockerfile"

  # 构建上下文里必须有源码，否则 build 出来是空壳
  case "$app" in
    fyqst) [ -d "$ctx/Server" ] || die "fyqst 缺 Server/，先跑 ./scripts/fetch-source.sh fyqst" ;;
    angel) [ -d "$ctx/data" ]   || die "angel 缺 data/，先跑 ./scripts/fetch-source.sh angel" ;;
    bxcq)  [ -d "$ctx/data" ]   || die "bxcq 缺 data/，先跑 ./scripts/fetch-source.sh bxcq" ;;
    jz)    [ -d "$ctx/home" ]   || die "jz 缺 home/，先跑 ./scripts/fetch-source.sh jz" ;;
  esac

  info "构建 $app-h5:$IMAGE_TAG（上下文 $(du -sh "$ctx" | cut -f1)）"
  docker_cmd build -t "$app-h5:$IMAGE_TAG" "$ctx"
  ok "$app-h5:$IMAGE_TAG 完成"
done

echo
docker_cmd images --filter 'reference=*-h5' --format 'table {{.Repository}}:{{.Tag}}\t{{.Size}}'
