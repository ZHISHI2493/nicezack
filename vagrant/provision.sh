#!/usr/bin/env bash
# ============================================================
# provision.sh —— 每台虚机内部的基础环境配置（由 Vagrant 调用）
# 参数：$1=节点名  $2=节点IP
# 幂等：可重复执行。
# ============================================================
set -euo pipefail
NODE_NAME="${1:-hadoop1}"
NODE_IP="${2:-192.168.56.101}"

echo "===== [provision] $NODE_NAME ($NODE_IP) ====="

# 1) 系统基础包 + 国内 apt 源加速
if [ -f /etc/apt/sources.list ]; then
  sed -i 's|http://archive.ubuntu.com/ubuntu|https://mirrors.aliyun.com/ubuntu|g' /etc/apt/sources.list 2>/dev/null || true
  sed -i 's|http://security.ubuntu.com/ubuntu|https://mirrors.aliyun.com/ubuntu|g' /etc/apt/sources.list 2>/dev/null || true
fi
apt-get update -y
DEBIAN_FRONTEND=noninteractive apt-get install -y \
  openssh-server chrony curl rsync net-tools vim \
  openjdk-8-jdk >/dev/null 2>&1 || \
DEBIAN_FRONTEND=noninteractive apt-get install -y \
  openjdk-8-jdk-headless openssh-server chrony curl rsync net-tools vim >/dev/null 2>&1

systemctl enable ssh --now 2>/dev/null || service ssh start

# 2) hosts 解析（三节点一致）
cat > /etc/hosts <<EOF
127.0.0.1 localhost
192.168.56.101 hadoop1
192.168.56.102 hadoop2
192.168.56.103 hadoop3
EOF

# 3) 时间同步：以 hadoop1 为内网时间源
if [ "$NODE_NAME" = "hadoop1" ]; then
  sed -i 's|^pool |#pool |' /etc/chrony/chrony.conf 2>/dev/null || true
  echo "server 127.127.1.0" >> /etc/chrony/chrony.conf
  echo "local stratum 10" >> /etc/chrony/chrony.conf
else
  sed -i 's|^pool |#pool |' /etc/chrony/chrony.conf 2>/dev/null || true
  echo "server hadoop1 iburst" >> /etc/chrony/chrony.conf
fi
systemctl restart chrony 2>/dev/null || service chrony restart
chronyc makestep >/dev/null 2>&1 || true

# 4) JDK 8 环境变量（探测真实路径）
# 注意：JDK8 的 java 在 <JDK>/jre/bin/java，dirname 两次会落到 .../jre，
# 需再去掉末尾的 /jre 才是真正的 JAVA_HOME（否则 Hadoop 报 JAVA_HOME 无效）。
JAVA_HOME=$(dirname $(dirname $(readlink -f $(which java))))
JAVA_HOME=${JAVA_HOME%/jre}
echo "JAVA_HOME=$JAVA_HOME"

# 5) 安装 Hadoop（幂等）
export HADOOP_HOME=/opt/hadoop/hadoop-3.3.6
if [ ! -d "$HADOOP_HOME" ]; then
  mkdir -p /opt/hadoop
  tar -xzf /tmp/hadoop-3.3.6.tar.gz -C /opt/hadoop
  ln -sfn "$HADOOP_HOME" /opt/hadoop/hadoop
fi

# 6) 下发配置（覆盖）
mkdir -p "$HADOOP_HOME/etc/hadoop"
cp -f /tmp/hadoop-conf/* "$HADOOP_HOME/etc/hadoop/"

# 修正 hadoop-env.sh 的 JAVA_HOME 为真实路径
sed -i "s|^export JAVA_HOME=.*|export JAVA_HOME=$JAVA_HOME|" "$HADOOP_HOME/etc/hadoop/hadoop-env.sh"

# 7) 创建数据目录
for d in tmp namenode datanode namesecondary pids; do
  mkdir -p "/opt/hadoop/data/$d"
done

# 8) 环境变量写入 profile（所有用户）
cat > /etc/profile.d/hadoop.sh <<EOF
export JAVA_HOME=$JAVA_HOME
export HADOOP_HOME=/opt/hadoop/hadoop-3.3.6
export HADOOP_CONF_DIR=\$HADOOP_HOME/etc/hadoop
export PATH=\$PATH:\$JAVA_HOME/bin:\$HADOOP_HOME/bin:\$HADOOP_HOME/sbin
EOF
chmod +x /etc/profile.d/hadoop.sh

echo "===== [provision] $NODE_NAME 完成 ====="
