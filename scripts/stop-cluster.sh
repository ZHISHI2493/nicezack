#!/usr/bin/env bash
# ============================================================
# stop-cluster.sh —— 停止全部 Hadoop 进程
# 幂等：可重复执行。
# ============================================================
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$HERE/env.sh"
export PATH="$HADOOP_HOME/bin:$HADOOP_HOME/sbin:$PATH"

log "停止 JobHistoryServer"
mapred --daemon stop historyserver 2>/dev/null || true

log "停止 YARN"
stop-yarn.sh

log "停止 HDFS"
stop-dfs.sh

log "已停止全部进程"
