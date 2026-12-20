#!/usr/bin/env bash
# ============================================================
# fix-and-start.sh —— 现场修复：补齐 root 用户环境变量 + 修正 JAVA_HOME + 启动集群
# 用法：在 hadoop1 上以 root 执行（bash fix-and-start.sh）
# 幂等：可重复执行。
# ============================================================
set -uo pipefail
HADOOP_HOME=/opt/hadoop/hadoop-3.3.6
CONF=$HADOOP_HOME/etc/hadoop

echo "===== [fix] 修正 JAVA_HOME（去掉多余的 /jre） ====="
REAL_JAVA_HOME=$(dirname $(dirname $(readlink -f $(which java))))
REAL_JAVA_HOME=${REAL_JAVA_HOME%/jre}
echo "JAVA_HOME -> $REAL_JAVA_HOME"
sed -i "s|^export JAVA_HOME=.*|export JAVA_HOME=$REAL_JAVA_HOME|" "$CONF/hadoop-env.sh"
sed -i "s|^export JAVA_HOME=.*|export JAVA_HOME=$REAL_JAVA_HOME|" /etc/profile.d/hadoop.sh

echo "===== [fix] 补齐 root 守护进程用户环境变量 ====="
# 先清理可能存在的旧定义，避免重复
sed -i '/^export HDFS_.*_USER=/d; /^export YARN_.*_USER=/d; /^export MAPRED_.*_USER=/d' "$CONF/hadoop-env.sh"
cat >> "$CONF/hadoop-env.sh" <<'EOF'

# 允许以 root 启动守护进程（Hadoop 3.x 必需）
export HDFS_NAMENODE_USER=root
export HDFS_DATANODE_USER=root
export HDFS_SECONDARYNAMENODE_USER=root
export YARN_RESOURCEMANAGER_USER=root
export YARN_NODEMANAGER_USER=root
export MAPRED_JOBHISTORY_USER=root
EOF

echo "===== [fix] 修正 JAVA_HOME 后同步 profile ====="
source /etc/profile.d/hadoop.sh

echo "===== [fix] 检查 namenode 是否已格式化 ====="
if [ ! -d "/opt/hadoop/data/namenode/current" ]; then
  echo "首次格式化 NameNode..."
  hdfs namenode -format -force
else
  echo "NameNode 已格式化，跳过"
fi

echo "===== [fix] 启动集群 ====="
start-dfs.sh
start-yarn.sh
mapred --daemon start historyserver

echo "===== [fix] 等待进程稳定（20s）====="
sleep 20

echo "===== [fix] 三节点进程检查 ====="
for n in hadoop1 hadoop2 hadoop3; do
  echo "----- $n -----"
  ssh -o StrictHostKeyChecking=no "root@$n" "source /etc/profile.d/hadoop.sh && jps" 2>&1
done

echo "===== [fix] Web UI 监听检查 ====="
netstat -tlnp 2>/dev/null | grep -E '9870|8088|19888' || echo "（无监听，请检查日志）"

echo "===== [fix] 完成 ====="