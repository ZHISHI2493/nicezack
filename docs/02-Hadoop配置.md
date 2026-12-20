# 02 · Hadoop 配置（基础任务 20 分）

## 考核点
四个 xml、hadoop-env.sh、workers 逐项到位，并说明各节点差异。

> 配置模板在 `conf/`，脚本会下发到 `$HADOOP_HOME/etc/hadoop/`。下面逐项讲"为什么这么配、配错会怎样"。

---

## 2.1 core-site.xml

**目的**：定义 HDFS 入口和临时目录。

**配置原文**：
```xml
<property>
  <name>fs.defaultFS</name>
  <value>hdfs://hadoop1:9000</value>
</property>
<property>
  <name>hadoop.tmp.dir</name>
  <value>/opt/hadoop/data/tmp</value>
</property>
```

**原理与影响**：
- `fs.defaultFS` 是客户端和 DataNode 找 NameNode 的唯一入口。写错主机名 → 全集群 HDFS 不可用。
- `hadoop.tmp.dir` 存 clusterID；格式化后各节点 clusterID 必须一致，否则 DataNode 起不来。

**验证**：`hdfs getconf -confKey fs.defaultFS` 应返回 `hdfs://hadoop1:9000`

---

## 2.2 hdfs-site.xml

**目的**：定义副本数、NameNode/DataNode 数据目录、SecondaryNameNode 检查点。

**配置原文**：
```xml
<property>
  <name>dfs.replication</name>
  <value>3</value>
</property>
<property>
  <name>dfs.namenode.name.dir</name>
  <value>file:///opt/hadoop/data/namenode</value>
</property>
<property>
  <name>dfs.datanode.data.dir</name>
  <value>file:///opt/hadoop/data/datanode</value>
</property>
<property>
  <name>dfs.namenode.secondary.http-address</name>
  <value>hadoop1:9868</value>
</property>
```

**原理与影响**：
- `dfs.replication=3` 是考核运维验证项（fsck 副本数）。写成 1 则副本验证失败。
- name.dir 只在 hadoop1 用，data.dir 只在 hadoop2/3 用，但配置文件三节点一致。
- 目录属主必须是 `hadoop` 用户，否则 `Permission denied`。

**验证**：`hdfs getconf -confKey dfs.replication` 应返回 `3`

---

## 2.3 mapred-site.xml

**目的**：指定 MapReduce 跑在 YARN 上，配置 JobHistoryServer。

**配置原文**：
```xml
<property>
  <name>mapreduce.framework.name</name>
  <value>yarn</value>
</property>
<property>
  <name>mapreduce.jobhistory.webapp.address</name>
  <value>hadoop1:19888</value>
</property>
```

**原理与影响**：
- `framework.name` 必须是 `yarn`；写成 `local` 会本地运行，8088 页面看不到作业。
- Hadoop 3.x 需显式声明 `HADOOP_MAPRED_HOME` 等环境变量，否则容器报类找不到。

**验证**：`yarn jar .../hadoop-mapreduce-examples-3.3.6.jar wordcount ...` 能在 8088 看到作业。

---

## 2.4 yarn-site.xml

**目的**：指定 ResourceManager 主机、Shuffle 服务、资源配额。

**配置原文**：
```xml
<property>
  <name>yarn.resourcemanager.hostname</name>
  <value>hadoop1</value>
</property>
<property>
  <name>yarn.nodemanager.aux-services</name>
  <value>mapreduce_shuffle</value>
</property>
```

**原理与影响**：
- `resourcemanager.hostname` 错 → NodeManager 连不上主节点，作业无法提交。
- `mapreduce_shuffle` 是 reduce 阶段拉取 map 输出的必要服务，缺失则作业失败。
- 虚拟机内存小，设 `vmem-check-enabled=false` 防止容器被误杀。

**验证**：`yarn node -list` 应列出 hadoop2:8042、hadoop3:8042 两个 NodeManager。

---

## 2.5 hadoop-env.sh

**目的**：告诉 Hadoop 用哪个 JDK。

**配置原文**：
```bash
export JAVA_HOME=/usr/lib/jvm/java-8-openjdk-amd64
export HADOOP_LOG_DIR=/opt/hadoop/logs
```

**原理与影响**：
- `JAVA_HOME` 写错 → 所有进程启动失败（`JAVA_HOME is not set`）。
- 三节点 JDK 路径可能不同，需要各节点一致（脚本统一下发同路径，安装时对齐）。

---

## 2.6 workers

**目的**：列出 DataNode/NodeManager 所在主机。

**配置原文**：
```
hadoop2
hadoop3
```

**原理与影响**：
- `start-dfs.sh`/`start-yarn.sh` 读这个文件远程拉起进程。
- 写错主机名 → SSH 失败；漏写节点 → 副本达不到 3。

---

## 2.7 各节点配置差异总结（答辩必答）

**答案：三节点配置文件内容完全相同，差异体现在"由谁启动什么进程"：**
- `core-site.xml` 的 `fs.defaultFS` 统一指向 hadoop1。
- `workers` 决定 DataNode/NodeManager 在 hadoop2/3 启动。
- NameNode 由 `start-dfs.sh` 在 hadoop1 启动（因为它是脚本执行机）。
- 配置一致是 Hadoop 的设计哲学：同一份配置分发到所有节点，靠主机名与角色脚本区分职责。

**验证截图命名**：`02-config/step1-core-site.png`、`02-config/step2-hdfs-site.png`、`02-config/step3-all-xml-cat.png`

---

## 常见问题
| 现象 | 原因 | 处理 |
| --- | --- | --- |
| `JAVA_HOME is not set` | env.sh 未配置 | 填正确 JDK 路径 |
| DataNode 起不来 | clusterID 不一致 | 删 data.dir 后重启（丢数据） |
| 8088 看不到作业 | framework.name=local | 改为 yarn |
| reduce 阶段失败 | shuffle 服务缺失 | 配 aux-services |
