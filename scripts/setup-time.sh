#!/usr/bin/env bash
# ============================================================
# setup-time.sh —— 时间同步（chrony，向主节点对齐）
# 幂等：重复执行会重启 chrony 并强制同步一次。
# 需 root：sudo bash setup-time.sh（三节点各自执行）
# ============================================================
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$HERE/env.sh"

[ "$(id -u)" -eq 0 ] || { err "请用 root/sudo 运行"; exit 1; }

if has chronyc; then
  log "chrony 已安装"
elif has ntpdate; then
  log "使用 ntpdate 同步一次"
  ntpdate -u "${NODE1_HOST}" || warn "ntpdate 同步失败"
  exit 0
else
  log "安装 chrony"
  if has yum; then yum install -y chrony >/dev/null; else apt-get install -y chrony >/dev/null; fi
fi

# 以主节点为时间源（内网 NTP）；若主节点无 NTP 服务，可改用公网 server
cat > /etc/chrony.conf <<EOF
server ${NODE1_HOST} iburst
driftfile /var/lib/chrony/drift
makestep 1.0 3
rtcsync
allow ${NODE1_IP}/24
logdir /var/log/chrony
EOF

systemctl enable chronyd --now >/dev/null 2>&1 || service chrony start
chronyc makestep >/dev/null 2>&1 || true
log "时间同步完成，验证：chronyc sources -v && date"
