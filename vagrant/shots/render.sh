#!/bin/bash
# Render a real terminal session onto the VM tty1 console for VirtualBox screenshot.
# Usage: bash render.sh <stage>
source /etc/profile.d/hadoop.sh 2>/dev/null
export HADOOP_HOME=/opt/hadoop/hadoop-3.3.6
export PATH=$HADOOP_HOME/bin:$HADOOP_HOME/sbin:$PATH

TTY=/dev/tty1
STAGE="$1"

w() { printf '%s\r\n' "$*" > $TTY; }
runsh() {
  printf 'root@hadoop1:~# %s\r\n' "$1" > $TTY
  bash -lc "$1" >> $TTY 2>&1
  printf '\r\n' > $TTY
}
runssh() {
  printf 'root@hadoop1:~# %s\r\n' "$1" > $TTY
  bash -lc "$2" >> $TTY 2>&1
  printf '\r\n' > $TTY
}
clear() { printf '\033[2J\033[H' > $TTY; }

case "$STAGE" in
  a1_before)
    clear
    w "===== OPS: DataNode Failure & Replica Recovery (1/5 baseline) ====="
    w ""
    runsh "source /etc/profile.d/hadoop.sh && hdfs dfsadmin -report 2>&1 | grep -E 'Live datanodes|Dead datanodes'"
    runsh "source /etc/profile.d/hadoop.sh && hdfs fsck /verify/verify.txt 2>&1 | grep -E 'replica|Status:|Number of data-nodes|Default replication|Average replication'"
    ;;
  a2_nodes)
    clear
    w "===== OPS: Replicas located on 2 DataNodes (2/5) ====="
    w ""
    runsh "source /etc/profile.d/hadoop.sh && hdfs fsck /verify/verify.txt -files -blocks -locations 2>&1 | grep -E 'blk_|/192.168'"
    ;;
  a3_stop)
    clear
    w "===== OPS: Stop DataNode on hadoop3 to simulate failure (3/5) ====="
    w ""
    runssh "ssh root@hadoop3 hadoop-daemon.sh stop datanode" "ssh -o StrictHostKeyChecking=no root@hadoop3 'source /etc/profile.d/hadoop.sh; hadoop-daemon.sh stop datanode 2>&1'"
    runssh "ssh root@hadoop3 jps" "ssh -o StrictHostKeyChecking=no root@hadoop3 'source /etc/profile.d/hadoop.sh; jps 2>&1'"
    ;;
  a4_dead)
    clear
    w "===== OPS: After failure - surviving node still serves the data (4/5) ====="
    w ""
    runssh "ssh root@hadoop3 jps" "ssh -o StrictHostKeyChecking=no root@hadoop3 'source /etc/profile.d/hadoop.sh; jps 2>&1'"
    runsh "source /etc/profile.d/hadoop.sh && hdfs fsck /verify/verify.txt -files -blocks -locations 2>&1 | grep -E 'blk_|/192.168|Status:'"
    runsh "source /etc/profile.d/hadoop.sh && hdfs dfs -cat /verify/verify.txt 2>&1"
    ;;
  a5_restart)
    clear
    w "===== OPS: Restart hadoop3 DataNode, replicas recover (5/5) ====="
    w ""
    runssh "ssh root@hadoop3 hadoop-daemon.sh start datanode" "ssh -o StrictHostKeyChecking=no root@hadoop3 'source /etc/profile.d/hadoop.sh; hadoop-daemon.sh start datanode 2>&1'"
    w "root@hadoop1:~# sleep 12   # wait for DataNode re-registration"
    sleep 12
    runsh "source /etc/profile.d/hadoop.sh && hdfs dfsadmin -report 2>&1 | grep -E 'Live datanodes'"
    runsh "source /etc/profile.d/hadoop.sh && hdfs fsck /verify/verify.txt 2>&1 | grep -E 'replica|Status:'"
    ;;

  b1_files)
    clear
    w "===== OPS: NameNode metadata fsimage / edits (1/3) ====="
    w ""
    runsh "ls -lh /opt/hadoop/data/namenode/current/ | grep -E 'fsimage|edits|seen_txid'"
    ;;
  b2_checkpoint)
    clear
    w "===== OPS: SecondaryNameNode checkpoint merges edits into fsimage (2/3) ====="
    w ""
    runsh "grep -iE 'Checkpoint done|Uploaded image|Checkpointer about' /opt/hadoop/logs/hadoop-root-secondarynamenode-hadoop1.log | tail -8"
    ;;
  b3_after)
    clear
    w "===== OPS: After checkpoint - fsimage advanced to latest txid (3/3) ====="
    w ""
    runsh "echo -n 'seen_txid = ' && cat /opt/hadoop/data/namenode/current/seen_txid"
    runsh "ls -lh /opt/hadoop/data/namenode/current/ | grep -E 'fsimage_0000000000000000106|edits_inprogress'"
    ;;

  *)
    clear
    w "unknown stage: $STAGE"
    ;;
esac
