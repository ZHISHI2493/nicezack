#!/usr/bin/env bash
# ============================================================
# init-cluster.sh —— 仅在 hadoop1 执行：格式化、启动、验证、生成证据
# 由 Vagrant 在 hadoop1 的 provision 阶段调用。
# ============================================================
set -uo pipefail
source /etc/profile.d/hadoop.sh

echo "===== [init] 初始化集群 ====="

# 仅首次格式化（幂等：已有 fsimage 则跳过）
if [ ! -d "/opt/hadoop/data/namenode/current" ]; then
  echo "首次格式化 NameNode..."
  hdfs namenode -format -force
else
  echo "NameNode 已格式化，跳过"
fi

# 启动 HDFS / YARN / JobHistory
start-dfs.sh
start-yarn.sh
mapred --daemon start historyserver

# 等待进程稳定
sleep 20

echo "===== [init] 进程检查 ====="
# 注意：Hadoop 守护进程由 Vagrant provisioner 以 root 启动，须用 root 身份 jps 才看得到；
# 已由 Vagrantfile 向 root 注入免密公钥（见 Vagrantfile ssh_pub 段）。
for n in hadoop1 hadoop2 hadoop3; do
  echo "----- $n -----"
  ssh -o StrictHostKeyChecking=no "root@$n" "source /etc/profile.d/hadoop.sh && jps"
done

echo "===== [init] 功能验证 ====="
echo "hello hadoop cluster" > /tmp/verify.txt
hdfs dfs -mkdir -p /verify 2>/dev/null
hdfs dfs -put -f /tmp/verify.txt /verify/verify.txt
echo "HDFS 读取结果："
hdfs dfs -cat /verify/verify.txt

echo "===== [init] WordCount ====="
hdfs dfs -rm -r /verify/out >/dev/null 2>&1 || true
yarn jar "$HADOOP_HOME/share/hadoop/mapreduce/hadoop-mapreduce-examples-3.3.6.jar" \
  wordcount /verify/verify.txt /verify/out >/dev/null 2>&1
echo "WordCount 结果："
hdfs dfs -cat /verify/out/part-r-00000 2>/dev/null || echo "（作业可能仍在运行，稍后手动验证）"

echo "===== [init] 副本与 fsck ====="
hdfs dfs -setrep -w 3 /verify/verify.txt >/dev/null 2>&1
hdfs fsck /verify/verify.txt -files -blocks -locations 2>/dev/null | head -20

echo "===== [init] 集群初始化完成 ====="
echo "Web UI（在宿主机浏览器打开，IP 为 192.168.56.101）："
echo "  NameNode:   http://192.168.56.101:9870"
echo "  ResourceManager: http://192.168.56.101:8088"
echo "  JobHistory: http://192.168.56.101:19888"
