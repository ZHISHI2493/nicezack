#!/usr/bin/env bash
# ============================================================
# setup-hosts.sh —— 主机名与 /etc/hosts 解析配置
# 幂等：重复执行不会重复写入；已正确配置则跳过。
# 需 root 权限运行：sudo bash setup-hosts.sh
# ============================================================
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$HERE/env.sh"

[ "$(id -u)" -eq 0 ] || { err "请用 root/sudo 运行"; exit 1; }

HOSTS_LINE="$NODE1_IP $NODE1_HOST $NODE2_IP $NODE2_HOST $NODE3_IP $NODE3_HOST"

log "写入 /etc/hosts（幂等）"
if grep -q "$NODE1_HOST" /etc/hosts; then
  log "/etc/hosts 已包含集群主机，跳过"
else
  cp /etc/hosts /etc/hosts.bak.$(date +%F) 2>/dev/null || true
  echo "$HOSTS_LINE" >> /etc/hosts
  log "已追加集群 hosts 解析"
fi

# 根据当前节点 IP 设置主机名
CURRENT_IP=$(hostname -I | awk '{print $1}')
case "$CURRENT_IP" in
  "$NODE1_IP") TARGET="$NODE1_HOST" ;;
  "$NODE2_IP") TARGET="$NODE2_HOST" ;;
  "$NODE3_IP") TARGET="$NODE3_HOST" ;;
  *) warn "当前 IP $CURRENT_IP 不在 env.sh 定义内，跳过主机名设置"; TARGET="" ;;
esac

if [ -n "$TARGET" ] && [ "$(hostname)" != "$TARGET" ]; then
  hostnamectl set-hostname "$TARGET"
  log "主机名已设为 $TARGET（需重新登录生效）"
else
  log "主机名已是 $(hostname)，无需修改"
fi

log "hosts 配置完成，验证：cat /etc/hosts && hostname"
