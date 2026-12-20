# hadoop-env.sh —— Hadoop 守护进程环境变量（全节点一致）
# 作用：告诉 Hadoop 用哪个 JDK、日志目录、PID 目录。
# 改错影响：JAVA_HOME 写错会导致所有进程启动失败（报 "JAVA_HOME is not set"）。

# 【必配】JDK 路径 —— 按各节点实际路径修改（三节点可不同路径，此处为示例）
export JAVA_HOME=/usr/lib/jvm/java-8-openjdk-amd64

# 【必配】Hadoop 日志与 PID 目录
export HADOOP_LOG_DIR=/opt/hadoop/logs
export HADOOP_PID_DIR=/opt/hadoop/data/pids

# 【建议】客户端与守护进程 JVM 参数（按内存调整）
export HADOOP_CLIENT_OPTS="-Xmx512m $HADOOP_CLIENT_OPTS"
export HADOOP_NAMENODE_OPTS="-Xmx1024m $HADOOP_NAMENODE_OPTS"
export HADOOP_DATANODE_OPTS="-Xmx512m $HADOOP_DATANODE_OPTS"

# 【必配】允许以 root 启动守护进程（Hadoop 3.x 默认禁止 root，必须显式声明）
# 说明：本方案由 Vagrant provisioner 以 root 启动进程，数据目录属主也是 root，
#       故统一用 root。若改用普通用户（如 hadoop），需同步 chown 数据目录并改这里。
export HDFS_NAMENODE_USER=root
export HDFS_DATANODE_USER=root
export HDFS_SECONDARYNAMENODE_USER=root
export YARN_RESOURCEMANAGER_USER=root
export YARN_NODEMANAGER_USER=root
export MAPRED_JOBHISTORY_USER=root

# 【建议】允许通过 ssh 远程启停时传递环境变量
export HADOOP_SSH_OPTS="-o StrictHostKeyChecking=no"
