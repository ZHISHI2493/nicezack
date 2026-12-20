#!/usr/bin/env bash
source /etc/profile.d/hadoop.sh
echo "=== HDFS 读写验证 ==="
echo "hello hadoop cluster 2026" > /tmp/verify.txt
hdfs dfs -mkdir -p /verify 2>&1
hdfs dfs -put -f /tmp/verify.txt /verify/verify.txt 2>&1
echo "--- 回读内容 ---"
hdfs dfs -cat /verify/verify.txt 2>&1
echo "--- 数据节点报告 ---"
hdfs dfsadmin -report 2>&1 | grep -E "Live datanodes|Configured Capacity|DFS Used"
echo "=== WordCount 验证 ==="
hdfs dfs -rm -r /verify/out >/dev/null 2>&1 || true
yarn jar "$HADOOP_HOME/share/hadoop/mapreduce/hadoop-mapreduce-examples-3.3.6.jar" wordcount /verify/verify.txt /verify/out >/dev/null 2>&1
echo "--- WordCount 结果 ---"
hdfs dfs -cat /verify/out/part-r-00000 2>&1
echo "=== 验证完成 ==="
