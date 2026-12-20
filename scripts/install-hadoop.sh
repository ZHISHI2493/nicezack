#!/usr/bin/env bash
# ============================================================
# install-hadoop.sh —— 解压 Hadoop 并下发配置（主节点执行）
# 幂等：已解压则跳过解压；配置覆盖写入，数据目录不删除。
# 前置：JDK、SSH 免密已完成；hadoop-3.3.6.tar.gz 已放到 $INSTALL_DIR
# ============================================================
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$HERE/env.sh"

[ "$(id -un)" = "$HADOOP_USER" ] || { err "请用 $HADOOP_USER 用户运行"; exit 1; }

TARBALL="$INSTALL_DIR/hadoop-${HADOOP_VERSION}.tar.gz"

# ① 解压（幂等）
if [ -d "$HADOOP_HOME" ]; then
  log "Hadoop 已解压：$HADOOP_HOME，跳过"
else
  [ -f "$TARBALL" ] || { err "找不到 $TARBALL，请先上传安装包"; exit 1; }
  log "解压 Hadoop 到 $INSTALL_DIR"
  tar -xzf "$TARBALL" -C "$INSTALL_DIR"
  ln -sfn "$HADOOP_HOME" "$INSTALL_DIR/hadoop"
fi

# ② 创建数据目录（幂等）
for dir in "$DATA_DIR/tmp" "$DATA_DIR/namenode" "$DATA_DIR/datanode" "$DATA_DIR/namesecondary" "$DATA_DIR/pids"; do
  mkdir -p "$dir"
done

# ③ 下发配置到 $HADOOP_HOME/etc/hadoop（幂等：覆盖）
log "下发 conf/ 配置文件"
cp -f "$HERE/../conf/"*.xml "$HADOOP_HOME/etc/hadoop/"
cp -f "$HERE/../conf/hadoop-env.sh" "$HADOOP_HOME/etc/hadoop/"
cp -f "$HERE/../conf/workers" "$HADOOP_HOME/etc/hadoop/"

# ④ 同步到从节点（用 scp 分发整个配置目录 + 数据目录占位）
for node in "${NODE2_HOST}" "${NODE3_HOST}"; do
  log "同步 Hadoop 与配置到 $node"
  ssh -o StrictHostKeyChecking=no "$HADOOP_USER@$node" "mkdir -p $INSTALL_DIR $DATA_DIR/datanode $DATA_DIR/tmp $DATA_DIR/pids"
  # 若从节点未解压，则整包分发（幂等）
  ssh -o StrictHostKeyChecking=no "$HADOOP_USER@$node" "[ -d $HADOOP_HOME ] || echo NEED" | grep -q NEED && \
    scp -o StrictHostKeyChecking=no "$TARBALL" "$HADOOP_USER@$node:$INSTALL_DIR/" && \
    ssh -o StrictHostKeyChecking=no "$HADOOP_USER@$node" "tar -xzf $TARBALL -C $INSTALL_DIR && ln -sfn $HADOOP_HOME $INSTALL_DIR/hadoop"
  scp -o StrictHostKeyChecking=no "$HADOOP_HOME/etc/hadoop/"* "$HADOOP_USER@$node:$HADOOP_HOME/etc/hadoop/"
done

# ⑤ 写入环境变量到 ~/.bashrc（幂等）
if ! grep -q 'HADOOP_HOME' "$HOME/.bashrc"; then
  cat >> "$HOME/.bashrc" <<EOF

export HADOOP_HOME=$HADOOP_HOME
export PATH=\$PATH:\$HADOOP_HOME/bin:\$HADOOP_HOME/sbin
export HADOOP_CONF_DIR=\$HADOOP_HOME/etc/hadoop
EOF
  log "已写入 ~/.bashrc"
else
  log "~/.bashrc 已含 HADOOP_HOME，跳过"
fi

log "安装完成。下一步：source ~/.bashrc && hdfs namenode -format（仅首次）"
