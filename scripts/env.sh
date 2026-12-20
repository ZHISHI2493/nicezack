#!/usr/bin/env bash
# ============================================================
# env.sh —— 全局参数（所有脚本的唯一参数源）
# 用法：在其它脚本开头 source env.sh
# 重要：这是你唯一需要按实际环境修改的文件！hosts 参数化就靠它。
# ============================================================

# ---------- 集群节点（按实际修改）----------
export NODE1_HOST=hadoop1
export NODE2_HOST=hadoop2
export NODE3_HOST=hadoop3

export NODE1_IP=192.168.56.101
export NODE2_IP=192.168.56.102
export NODE3_IP=192.168.56.103

export ALL_NODES=("$NODE1_HOST" "$NODE2_HOST" "$NODE3_HOST")
export ALL_IPS=("$NODE1_IP" "$NODE2_IP" "$NODE3_IP")

# ---------- 部署用户与路径 ----------
export HADOOP_USER=hadoop
export HADOOP_VERSION=3.3.6
export HADOOP_HOME=/opt/hadoop/hadoop-3.3.6
export INSTALL_DIR=/opt/hadoop
export DATA_DIR=/opt/hadoop/data
export JAVA_HOME=/usr/lib/jvm/java-8-openjdk-amd64

# ---------- 本仓库在集群上的路径（用 scp 分发后的位置）----------
export PROJECT_DIR=/opt/hadoop-cluster

# ---------- 工具函数 ----------
log()  { echo "[INFO] $(date '+%H:%M:%S') $*"; }
warn() { echo "[WARN] $(date '+%H:%M:%S') $*"; }
err()  { echo "[ERROR] $(date '+%H:%M:%S') $*" >&2; }

# 判断命令是否存在
has() { command -v "$1" >/dev/null 2>&1; }

# 是否在指定节点名中（用于脚本内分支）
is_master() { [ "$(hostname)" = "$NODE1_HOST" ]; }
