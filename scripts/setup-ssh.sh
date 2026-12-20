#!/usr/bin/env bash
# ============================================================
# setup-ssh.sh —— SSH 免密登录配置（主节点生成密钥并分发公钥）
# 幂等：公钥已存在则复用；authorized_keys 去重写入。
# 在主节点 hadoop1 以 hadoop 用户运行：bash setup-ssh.sh
# ============================================================
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$HERE/env.sh"

[ "$(id -un)" = "$HADOOP_USER" ] || { err "请用 $HADOOP_USER 用户运行"; exit 1; }

KEY="$HOME/.ssh/id_rsa"
if [ ! -f "$KEY" ]; then
  log "生成 RSA 密钥对"
  ssh-keygen -t rsa -P '' -f "$KEY"
else
  log "密钥已存在，复用：$KEY"
fi

# 先把本机公钥加入自己的 authorized_keys
cat "$KEY.pub" >> "$HOME/.ssh/authorized_keys"
sort -u "$HOME/.ssh/authorized_keys" -o "$HOME/.ssh/authorized_keys"
chmod 600 "$HOME/.ssh/authorized_keys"
chmod 700 "$HOME/.ssh"

# 分发公钥到其它节点（首次需输入密码）
for node in "${ALL_NODES[@]}"; do
  log "分发公钥到 $node（首次需输入密码）"
  ssh-copy-id -o StrictHostKeyChecking=no "$HADOOP_USER@$node" || warn "[$node] ssh-copy-id 失败，请手动检查"
done

log "验证免密：for n in ${ALL_NODES[*]}; do ssh $n hostname; done"
