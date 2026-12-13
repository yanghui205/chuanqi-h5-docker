#!/bin/bash
# 体检：容器状态 + 网页端口 + 游戏网关端口
set -eu
# shellcheck disable=SC1091
. "$(dirname "$0")/lib.sh"

printf '%-8s %-10s %-12s %-10s %s\n' 项目 容器 网页 数据库 可访问性
for app in $ALL_APPS; do
  st="$(docker_cmd inspect -f '{{.State.Status}}' "$app" 2>/dev/null || echo 未创建)"
  web="$(app_web_port "$app")"
  db="$(app_db_port "$app")"
  code="$(curl -s -o /dev/null -m 5 -w '%{http_code}' "http://127.0.0.1:$web/" 2>/dev/null || echo 000)"
  printf '%-8s %-10s :%-11s %-10s HTTP %s\n' "$app" "$st" "$web" "$db" "$code"
done

echo
info "游戏网关端口"
for app in $ALL_APPS; do
  ports="$(docker_cmd exec "$app" sh -c 'ss -lnt 2>/dev/null' 2>/dev/null | awk 'NR>1{print $4}' | sed 's/.*://' | sort -un | grep -vE '^(22|53|80|443)$' | tr '\n' ' ' || true)"
  [ -n "$ports" ] && printf '%-8s %s\n' "$app" "$ports"
done
