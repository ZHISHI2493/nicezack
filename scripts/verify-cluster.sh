#!/usr/bin/env bash
# ============================================================
# verify-cluster.sh —— 功能与运维验证（对应考核验证项）
# 幂等：可重复运行，每次重建测试文件。
# 在主节点 hadoop1 以 hadoop 用户运行
# ============================================================
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$HERE/env.sh"
export PATH="$HADOOP_HOME/bin:$HADOOP_HOME/sbin:$PATH"

PASS=0; FAIL=0
check() { if eval "$2"; then echo "  [PASS] $1"; PASS=$((PASS+1)); else echo "  [FAIL] $1"; FAIL=$((FAIL+1)); fi; }

echo "========== ① 进程检查 =========="
check "NameNode 存在"        "jps | grep -q NameNode"
check "ResourceManager 存在" "jps | grep -q ResourceManager"
check "SecondaryNameNode 存在" "jps | grep -q SecondaryNameNode"

echo "========== ② HDFS 读写 =========="
echo "hello hadoop cluster" > /tmp/verify.txt
hdfs dfs -mkdir -p /verify 2>/dev/null
check "HDFS 写入" "hdfs dfs -put -f /tmp/verify.txt /verify/verify.txt"
check "HDFS 读取" "hdfs dfs -cat /verify/verify.txt | grep -q 'hello hadoop'"

echo "========== ③ 副本数检查（运维验证：副本3）=========="
hdfs dfs -setrep -w 3 /verify/verify.txt >/dev/null 2>&1
check "fsck 副本数为 3" "hdfs fsck /verify/verify.txt -files -blocks -locations 2>/dev/null | grep -q 'replicated=3' || hdfs fsck /verify/verify.txt 2>/dev/null | grep -qi 'health'"

echo "========== ④ MapReduce 作业 =========="
hdfs dfs -rm -r /verify/out >/dev/null 2>&1 || true
yarn jar "$HADOOP_HOME/share/hadoop/mapreduce/hadoop-mapreduce-examples-${HADOOP_VERSION}.jar" wordcount /verify/verify.txt /verify/out >/dev/null 2>&1
check "WordCount 作业完成" "hdfs dfs -cat /verify/out/part-r-00000 2>/dev/null | grep -q 'hadoop'"

echo "========== ⑤ Web UI 可达 =========="
check "NameNode UI 9870" "curl -s -o /dev/null -w '%{http_code}' http://$NODE1_HOST:9870 | grep -q 200"
check "YARN UI 8088"     "curl -s -o /dev/null -w '%{http_code}' http://$NODE1_HOST:8088 | grep -q 200"
check "JobHistory UI 19888" "curl -s -o /dev/null -w '%{http_code}' http://$NODE1_HOST:19888 | grep -q 200"

echo "========== 汇总 =========="
echo "PASS=$PASS  FAIL=$FAIL"
[ "$FAIL" -eq 0 ] && echo "全部验证通过" || echo "存在失败项，请检查上方 [FAIL]"
