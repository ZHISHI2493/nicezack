#!/usr/bin/env bash
# ============================================================
# start-cluster.sh —— 启动 HDFS + YARN + JobHistoryServer
# 幂等：先停再起，避免残留进程导致端口冲突。
# 在主节点 hadoop1 以 hadoop 用户运行
# ============================================================
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$HERE/env.sh"

[ "$(id -un)" = "$HADOOP_USER" ] || { err "请用 $HADOOP_USER 用户运行"; exit 1; }
export PATH="$HADOOP_HOME/bin:$HADOOP_HOME/sbin:$PATH"

log "启动前先清理残留进程（幂等）"
bash "$HERE/stop-cluster.sh" >/dev/null 2>&1 || true

log "启动 HDFS"
start-dfs.sh

log "启动 YARN"
start-yarn.sh

log "启动 JobHistoryServer"
mr-jobhistory-daemon.sh start historyserver 2>/dev/null || mapred --daemon start historyserver

log "各节点进程如下："
for node in "${ALL_NODES[@]}"; do
  echo "----- $node -----"
  ssh -o StrictHostKeyChecking=no "$HADOOP_USER@$node" "jps"
done
log "启动完成。HDFS UI: http://$NODE1_HOST:9870  YARN UI: http://$NODE1_HOST:8088"
