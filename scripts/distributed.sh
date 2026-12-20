#!/usr/bin/env bash
# ============================================================
# distributed.sh —— 集群命令/文件分发工具（供其它脚本调用）
# 用法：
#   bash distributed.sh cmd  "要执行的命令"
#   bash distributed.sh scp  <本地路径> <远程目标目录>
# 依赖：SSH 免密已配置（先跑 setup-ssh.sh）
# ============================================================
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$HERE/env.sh"

ACTION="${1:-}"
shift || true

case "$ACTION" in
  cmd)
    CMD="$*"
    for node in "${ALL_NODES[@]}"; do
      log "[$node] 执行: $CMD"
      ssh -o StrictHostKeyChecking=no "$HADOOP_USER@$node" "$CMD" || err "[$node] 执行失败"
    done
    ;;
  scp)
    SRC="$1"; DEST="$2"
    for node in "${ALL_NODES[@]}"; do
      log "[$node] 分发 $SRC -> $DEST"
      ssh -o StrictHostKeyChecking=no "$HADOOP_USER@$node" "mkdir -p $DEST"
      scp -o StrictHostKeyChecking=no -r "$SRC" "$HADOOP_USER@$node:$DEST"
    done
    ;;
  *)
    err "用法: $0 {cmd|scp} ..."; exit 1 ;;
esac
