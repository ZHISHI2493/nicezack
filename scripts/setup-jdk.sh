#!/usr/bin/env bash
# ============================================================
# setup-jdk.sh —— JDK 8 安装（三节点一致）
# 幂等：已安装 java 且版本匹配则跳过。
# 需 root：sudo bash setup-jdk.sh
# ============================================================
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$HERE/env.sh"

[ "$(id -u)" -eq 0 ] || { err "请用 root/sudo 运行"; exit 1; }

if has java && java -version 2>&1 | grep -q '1\.8'; then
  log "JDK 8 已安装：$(java -version 2>&1 | head -1)"
  exit 0
fi

log "安装 OpenJDK 8"
if has yum; then
  yum install -y java-1.8.0-openjdk java-1.8.0-openjdk-devel >/dev/null
elif has apt-get; then
  apt-get update >/dev/null && apt-get install -y openjdk-8-jdk >/dev/null
else
  err "未识别包管理器，请手动安装 JDK 8"; exit 1
fi

log "JDK 安装完成，验证：java -version && echo \$JAVA_HOME"
warn "请确认 JAVA_HOME=$JAVA_HOME 与实际路径一致（见 hadoop-env.sh）"
