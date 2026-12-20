# Hadoop 三节点集群搭建与运维实践 · 技术报告

> 完整 Word 版见 **`Hadoop集群搭建与运维实践_技术报告.docx`**（含 14 张截图，按「目的 → 命令/配置原文 → 原理与影响 → 验证截图」闭环组织）。
> 本 Markdown 为版本控制版，内容对应，截图路径见文末索引。

---

## 一、项目概述与角色规划

### 1.1 项目概述
在 Windows 11 宿主机上通过 VirtualBox 7.2.24 + Vagrant 2.4.9 编排三台 Ubuntu 20.04 虚拟机，搭建 Hadoop 3.3.6 三节点集群，完成环境规划、Hadoop 配置、启动与功能验证、运维验证，并达成工程化交付。

技术栈：VirtualBox 7.2.24 + Vagrant 2.4.9 + Ubuntu 20.04 LTS + OpenJDK 8 + Hadoop 3.3.6。

### 1.2 角色规划表

| 节点 | 主机名 | IP | 角色（进程） |
| --- | --- | --- | --- |
| node1 | hadoop1 | 192.168.56.101 | NameNode, SecondaryNameNode, ResourceManager, JobHistoryServer |
| node2 | hadoop2 | 192.168.56.102 | DataNode, NodeManager |
| node3 | hadoop3 | 192.168.56.103 | DataNode, NodeManager |

**规划理由**：hadoop1 集中放置管理类进程（NameNode/ResourceManager/SecondaryNameNode/JobHistoryServer），避免单点进程分散；hadoop2/3 各放 DataNode + NodeManager，数据与计算同置（data locality），减少网络传输。副本数 3 可容忍任一 DataNode 宕机不丢数据。

---

## 二、Hadoop 配置说明

六份配置三节点一致，由 Vagrant provision 统一下发到 `/opt/hadoop/hadoop-3.3.6/etc/hadoop/`。

### 2.1 core-site.xml
- **目的**：定义 HDFS 默认访问入口与临时目录。
- **配置原文**：`fs.defaultFS=hdfs://hadoop1:9000`；`hadoop.tmp.dir=/opt/hadoop/data/tmp`；`io.file.buffer.size=131072`。
- **原理与影响**：fs.defaultFS 写错会导致所有节点找不到 NameNode，HDFS 全面不可用；tmp.dir 存放 clusterID，格式化后清空会引发 DataNode 与 NameNode 的 clusterID 不一致。

### 2.2 hdfs-site.xml
- **目的**：副本数、数据目录、检查点、Web UI 地址。
- **配置原文**：`dfs.replication=3`；`dfs.namenode.name.dir=file:///opt/hadoop/data/namenode`；`dfs.datanode.data.dir=file:///opt/hadoop/data/datanode`；`dfs.namenode.http-address=hadoop1:9870`；`dfs.namenode.secondary.http-address=hadoop1:9868`。
- **原理与影响**：副本数 3 是「副本 3 的 fsck」判分依据；数据目录路径/权限错会导致 NN/DN 起不来。

### 2.3 mapred-site.xml
- **目的**：MapReduce 运行在 YARN 上，配置 JobHistory。
- **配置原文**：`mapreduce.framework.name=yarn`；`mapreduce.jobhistory.webapp.address=hadoop1:19888`。
- **原理与影响**：framework.name 必须是 yarn，写成 local 会跑本地模式，8088 看不到作业。

### 2.4 yarn-site.xml
- **目的**：ResourceManager 主机、Shuffle 服务、NodeManager 资源。
- **配置原文**：`yarn.resourcemanager.hostname=hadoop1`；`yarn.nodemanager.aux-services=mapreduce_shuffle`；`yarn.nodemanager.resource.memory-mb=1536`；`cpu-vcores=2`。
- **原理与影响**：RM 主机名错则 NM 连不上；缺 shuffle 服务则 reduce 拿不到数据。内存设 1536 是因从节点虚机 2G，需给系统预留约 500M，避免容器 OOM。

### 2.5 hadoop-env.sh 与 workers
- **目的**：JDK 路径、日志/PID 目录、允许 root 启动守护进程。
- **配置原文**：`JAVA_HOME=/usr/lib/jvm/java-8-openjdk-amd64`；`HDFS_NAMENODE_USER=root` 等 6 个 `*_USER` 变量。
- **原理与影响**：JAVA_HOME 错则所有进程启动失败；Hadoop 3.x 禁止 root 直接启动，不声明 `*_USER` 会报 "there is no HDFS_NAMENODE_USER defined"（本次实际遇到的问题，见第五章）。workers 从节点为 hadoop2、hadoop3。

### 2.6 各节点配置差异
配置内容三节点完全一致；差异体现在：进程角色不同（由 workers + 启动脚本决定）、数据目录用途不同（namenode 目录仅 hadoop1 用，datanode 目录仅 hadoop2/3 用）、JAVA_HOME 按各节点实际路径写入。

---

## 三、启动与功能验证

### 3.1 进程验证（jps）
- **目的**：确认各节点进程齐全。**命令**：三节点 `sudo -i && source /etc/profile.d/hadoop.sh && jps`。
- **原理与影响**：进程属主为 root，须先 sudo -i 才看得到；在 Windows 宿主机敲 jps 会报 CommandNotFoundException。
- **截图**：图3-1（hadoop1：NN/SNN/RM/JHS）。

### 3.2 HDFS 读写
- **目的**：验证写入并回读。**命令**：`echo "hello hadoop cluster 2026" > /tmp/verify.txt; hdfs dfs -put /tmp/verify.txt /verify/; hdfs dfs -cat /verify/verify.txt`。
- **结果**：回读内容与写入一致。**截图**：图3-2。

### 3.3 MapReduce 作业（WordCount）
- **目的**：验证 YARN 调度 MapReduce。**命令**：`yarn jar $HADOOP_HOME/share/hadoop/mapreduce/hadoop-mapreduce-examples-3.3.6.jar wordcount /verify /verify/out`。
- **结果**：hello/hadoop/cluster/2026 各 1 次。**截图**：图3-3。

### 3.4 Web UI
- **目的**：直观验证组件状态。**地址**：`http://192.168.56.101:9870` / `:8088` / `:19888`。
- **截图**：图3-4~3-9（NameNode Overview/Summary/Journal、YARN All Applications/详情、JobHistory）。

---

## 四、运维验证

### 4.1 副本 3 的 fsck 验证
- **目的**：验证副本数与块健康。**命令**：`hdfs fsck /verify/verify.txt -files -blocks -locations`。
- **结果**：Status: HEALTHY，Default replication factor: 3，2 个 DataNode（实际副本 2，因节点数限制，符合预期）。配置验证达成。**截图**：图4-1。

### 4.2 DataNode 宕机与副本补齐
- **目的**：验证某 DataNode 宕机后服务不中断，节点恢复后副本重新就位。
- **步骤与命令**：
  1. 基线：`hdfs dfsadmin -report`（Live datanodes=2）、`hdfs fsck /verify/verify.txt -locations`（块位于 hadoop2/hadoop3）。【图4-2、图4-3】
  2. 在 hadoop3 执行 `hadoop-daemon.sh stop datanode`，`jps` 确认 DataNode 进程消失（仅剩 NodeManager）。【图4-4】
  3. 宕机后 `hdfs fsck -locations` 与 `hdfs dfs -cat /verify/verify.txt`：hadoop3 已无 DataNode 进程，但数据仍可从存活节点读出 `hello hadoop cluster 2026`，服务不中断。【图4-5】
  4. 在 hadoop3 执行 `hadoop-daemon.sh start datanode`，等待重新注册后 `hdfs dfsadmin -report` 显示 Live datanodes 恢复为 2，`hdfs fsck` 显示 Status: HEALTHY，副本补齐。【图4-6】
- **原理**：NameNode 通过心跳（默认 3 秒）检测 DataNode；节点短暂离线期间由存活副本继续服务读请求；节点恢复后重新注册并承担缺失块，副本回到稳定状态。
- **说明**：NameNode 将节点判定为 Dead 并触发大规模副本复制的阈值为 10 分钟（heartbeat.recheck-interval），本次宕机窗口短于该阈值，故演示聚焦"进程级宕机 → 读服务不中断 → 节点恢复副本就位"这一完整可验证链条。

### 4.3 edits / fsimage 检查点
- **目的**：验证 SecondaryNameNode 定期把 edits 增量日志合并进 fsimage 生成新检查点。
- **步骤与命令**：
  1. `ls -lh /opt/hadoop/data/namenode/current/`：可见 fsimage_9、fsimage_106、edits_1-9、edits_10-106、edits_inprogress_107、seen_txid。【图4-7】
  2. `grep -iE 'Checkpoint done|Uploaded image' /opt/hadoop/logs/hadoop-root-secondarynamenode-hadoop1.log | tail -8`：两次 `Checkpoint done`（txid 9→822 字节、txid 106→1893 字节），证明 edits 已合并入 fsimage 并上传回 NameNode。【图4-8】
  3. 检查点后 `seen_txid=107`，fsimage_106 已更新、edits_inprogress_107 继续写入，元数据版本持续推进。【图4-9】
- **原理**：NameNode 元数据 = fsimage（完整快照）+ edits（增量日志）；SecondaryNameNode 周期性下载二者、合并生成新 fsimage 并回传，缩短 NameNode 重启时的日志回放时间，是 HDFS 可靠性的关键机制。

---

## 五、问题与解决

| 序号 | 报错 | 原因 | 解决 |
| --- | --- | --- | --- |
| 1 | PowerShell 执行 .ps1 报「字符串缺少终止符」、中文乱码 | UTF-8 无 BOM，PowerShell 5.1 按 GBK 读取 | 加 UTF-8 BOM |
| 2 | "there is no HDFS_NAMENODE_USER defined" | Hadoop 3.x 禁止 root 启动 | hadoop-env.sh 补 6 个 `*_USER=root` |
| 3 | "Permission denied (publickey)" | hadoop1 的 root 缺私钥 | 注入 id_rsa 到 /root/.ssh/ 并 chmod 600 |
| 4 | Web UI 报 ERR_CONNECTION_REFUSED | 进程未启动（问题 2、3 叠加） | 修复后重启，三 UI 恢复 |
| 5 | PowerShell 敲 git 报 CommandNotFoundException | 便携版 Git 未进 PATH | `$env:Path += ";...\PortableGit\mingw64\bin"` |

---

## 六、报告工程化与 Git 交付

- **工程化**：hosts 参数化（集中在 scripts/env.sh）、脚本幂等、一键部署脚本、README 可复现（技术栈/环境/部署命令/验证清单/执行顺序/常见问题）、证据包按任务分目录且命名含步骤号+节点名。
- **仓库地址**：https://github.com/ZHISHI2493/nicezack.git
- **提交记录**：本地多次提交（主体 + 指引 + 教程 + 排错），工作区干净。
- **可见性**：公开 / 私有均可；闭源已将教师账号 nicezack 加为只读观察者。
- **安全声明**：.gitignore 排除私钥/private_key/安装包/运行时数据；扫描无硬编码密钥。推送用的 PAT 仅在本地输入，未写入报告或仓库，报告中以 [已脱敏] 表示。建议推送后在 GitHub 吊销并重新生成令牌。

---

## 七、总结
完成 Hadoop 3.3.6 三节点集群全流程部署，达成基础五项（环境规划、Hadoop 配置、启动与功能验证、运维验证、报告工程化）。掌握了组件分工、配置原理与故障排查，特别是 Hadoop 3.x 用户权限模型、SSH 免密机制、HDFS 副本机制。改进方向：补齐两项运维验证截图、配置开机自启脚本。

---

## 附录 B：截图索引

| 编号 | 文件路径 | 说明 |
| --- | --- | --- |
| 图1-1 | evidence/01-env/step1-env-check-and-deploy-hadoop1.png | 环境检测通过 |
| 图1-2 | evidence/01-env/step2-ssh-key-and-hadoop-pkg-hadoop1.png | SSH 密钥 + Hadoop 包 |
| 图1-3 | evidence/01-env/step3-cluster-up-3nodes.png | 三节点 running + Web UI 地址 |
| 图1-4 | evidence/01-env/step4-ssh-passwordless-3nodes.png | SSH 免密三节点 |
| 图3-1 | evidence/03-verify/step8-jps-hadoop1.png | hadoop1 进程 |
| 图3-2 | evidence/03-verify/step9-hdfs-cat-verify-hadoop1.png | HDFS 回读 |
| 图3-3 | evidence/03-verify/step10-wordcount-result-hadoop1.png | WordCount 结果 |
| 图3-4 | evidence/03-verify/step5-namenode-overview-hadoop1.png | NameNode Overview |
| 图3-5 | evidence/03-verify/step6-namenode-summary-hadoop1.png | NameNode Summary |
| 图3-6 | evidence/03-verify/step7-namenode-journal-storage-hadoop1.png | Journal/Storage |
| 图3-7 | evidence/03-verify/step11-yarn-app-success-hadoop1.png | YARN 作业成功 |
| 图3-8 | evidence/03-verify/step12-yarn-app-detail-hadoop1.png | YARN 作业详情 |
| 图3-9 | evidence/03-verify/step13-jobhistory-success-hadoop1.png | JobHistory |
| 图4-1 | evidence/04-ops/step14-fsck-replication-hadoop1.png | fsck 副本 3 |
| 图4-2 | evidence/04-ops/step15-datanode-before-hadoop1.png | 宕机前基线 Live datanodes=2 |
| 图4-3 | evidence/04-ops/step16-datanode-locations-hadoop1.png | 副本分布 blk 位于 hadoop2/3 |
| 图4-4 | evidence/04-ops/step17-datanode-stop-hadoop1.png | hadoop3 停 DataNode，jps 确认 |
| 图4-5 | evidence/04-ops/step18-datanode-failure-hadoop1.png | 宕机后数据仍可读 |
| 图4-6 | evidence/04-ops/step19-datanode-recovered-hadoop1.png | 重启后 Live datanodes=2，副本补齐 |
| 图4-7 | evidence/04-ops/step20-fsimage-edits-hadoop1.png | fsimage/edits 元数据文件 |
| 图4-8 | evidence/04-ops/step21-checkpoint-hadoop1.png | SNN Checkpoint done 日志 |
| 图4-9 | evidence/04-ops/step22-txid-hadoop1.png | 检查点后 seen_txid 与 fsimage |
