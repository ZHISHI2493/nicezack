# Hadoop 三节点集群搭建与运维实践

> 在三节点集群上完成 Hadoop 部署、功能验证与运维验证，并从拓展模块中任选组合。
> 本仓库包含可直接落地的配置模板、幂等脚本、逐项命令详解、技术报告模板与过程证据包结构。

---

## 1. 技术栈与环境

| 项目 | 选型 | 说明 |
| --- | --- | --- |
| 操作系统 | CentOS 7 / Ubuntu 22.04 | 三台同版本，内核一致 |
| JDK | OpenJDK 8 (1.8.0_XXX) | Hadoop 3.x 推荐 8 或 11，全节点一致 |
| Hadoop | 3.3.6 | 二进制包 `hadoop-3.3.6.tar.gz` |
| 节点数 | 3 | 1 主 2 从（基础）/ HA 增强（拓展） |
| SSH | openssh-server | 主节点免密登录各节点 |
| 时间同步 | chrony / ntpdate | 全节点时间偏差 < 30s |
| 部署用户 | `hadoop` | 禁止用 root 直接跑 Hadoop 进程 |

> 仓库名示例：`nicezack`。请将文中 IP、主机名、用户名替换为你自己的实际值，**不要提交任何密钥或真实凭据**。

---

## 2. 角色规划表

### 2.1 基础任务角色（默认）

| 节点 | 主机名 | 示例 IP | NameNode | SecondaryNameNode | DataNode | ResourceManager | NodeManager | JobHistoryServer |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| node1 | hadoop1 | 192.168.56.101 | ✅ | ✅ | — | ✅ | — | ✅ |
| node2 | hadoop2 | 192.168.56.102 | — | — | ✅ | — | ✅ | — |
| node3 | hadoop3 | 192.168.56.103 | — | — | ✅ | — | ✅ | — |

**为什么这样规划**：主节点承载 NameNode（元数据）与 ResourceManager（资源调度），二者都是单点且吃内存；两个从节点各跑 DataNode + NodeManager，负责数据存储与计算。SecondaryNameNode 放在主节点，仅做 edits/fsimage 合并检查点，不参与实时服务。

> 说明：基础任务中 NameNode 是单点。拓展任务"高可用增强"会把它改造成双 NameNode + ZKFC 自动切换，角色规划随之变化（见 `docs/06-拓展任务.md`）。

### 2.2 各节点配置差异（关键）

| 配置文件 | hadoop1 | hadoop2 / hadoop3 |
| --- | --- | --- |
| `core-site.xml` | 相同 | 相同 |
| `hdfs-site.xml` | 含 SecondaryNameNode 配置 | 相同（副本数一致） |
| `mapred-site.xml` | 相同 | 相同 |
| `yarn-site.xml` | 相同 | 相同 |
| `hadoop-env.sh` | 相同 | 相同 |
| `workers` | 相同（列出 hadoop2、hadoop3） | 相同 |

> 三节点的配置文件内容**完全一致**，差异只体现在"启动时由脚本在该节点拉起对应进程"。这是 Hadoop 的设计：`workers` 文件决定 DataNode/NodeManager 在哪启动，而 `core-site.xml` 的 `fs.defaultFS` 指向 NameNode 所在主机。

---

## 3. 目录结构

```
hadoop-cluster/
├── README.md                 # 本文件：总览、角色规划、执行顺序、验证清单
├── REPORT.md                 # 技术报告模板（按闭环书写）
├── .gitignore                # 排除密钥与真实凭据
├── conf/                     # Hadoop 配置模板（四 xml + env + workers）
│   ├── core-site.xml
│   ├── hdfs-site.xml
│   ├── mapred-site.xml
│   ├── yarn-site.xml
│   ├── hadoop-env.sh
│   └── workers
├── scripts/                  # 幂等脚本（hosts 参数化）
│   ├── env.sh                # 全局参数：IP、主机名、路径（先改这里）
│   ├── setup-hosts.sh        # 主机名与 hosts 解析
│   ├── setup-ssh.sh          # SSH 免密
│   ├── setup-time.sh         # 时间同步
│   ├── setup-jdk.sh          # JDK 安装
│   ├── install-hadoop.sh     # 解压、配置下发
│   ├── start-cluster.sh      # 启动全部进程
│   ├── stop-cluster.sh       # 停止全部进程
│   ├── verify-cluster.sh     # 五项功能与运维验证
│   └── distributed.sh        # 集群内分发脚本
├── docs/                     # 逐项命令详解（目的→命令→原理→验证→排错）
│   ├── 01-环境与规划.md
│   ├── 02-Hadoop配置.md
│   ├── 03-启动与功能验证.md
│   ├── 04-运维验证.md
│   ├── 05-报告与工程化.md
│   └── 06-拓展任务.md
└── evidence/                 # 过程证据包（截图按任务分目录）
    ├── 01-env/               # 环境与规划
    ├── 02-config/            # Hadoop 配置
    ├── 03-verify/            # 功能验证
    ├── 04-ops/               # 运维验证
    └── 05-extend/            # 拓展任务
```

---

## 4. 执行顺序

### 4.1 本机 Windows 部署（当前采用：VirtualBox + Vagrant）

> 用户已改回 VirtualBox + Vagrant 路线：**一条 `vagrant up` 命令自动建三台 Ubuntu、配 SSH 免密/JDK/Hadoop、格式化、启动、验证**。
> 详见根目录 **`部署指引.md`** 与 **`手把手教程.html`**（交互式、可勾选、命令一键复制）。

```
①  BIOS 开启虚拟化（华硕 TUF：F2 → F7 → Advanced → CPU Configuration → SVM Mode → Enabled）
②  安装 installers\ 里的 VirtualBox 与 Vagrant（或由一键脚本自动弹 UAC 安装）
③  PowerShell 运行：.\scripts\一键部署.ps1
     （等价于：先 .\scripts\01-gen-keys.ps1 生成密钥，再 vagrant up）
④  等 15-40 分钟，浏览器打开 http://192.168.56.101:9870 / :8088 / :19888 验收
```

`Vagrantfile` + `vagrant/*.sh` 自动完成三台虚机创建、SSH 免密（root+vagrant 双用户）、JDK8、Hadoop 配置、格式化、启动与验证。Hadoop 包用 `installers/hadoop-3.3.6.tar.gz`（Vagrant 自动注入虚机）。

> 注：早期 VMware 原生克隆方案的文件已归档到 `_archive-vmware/`（当前未采用，无需理会）。

### 4.2 手动部署（已有 Linux 三节点时）

```
① 改参数        →  scripts/env.sh（IP、主机名、用户、Hadoop 版本）  【所有脚本的参数源】
② 环境规划      →  scripts/setup-hosts.sh   （三节点主机名 + hosts）
③ SSH 免密      →  scripts/setup-ssh.sh     （主节点生成密钥，分发公钥）
④ 时间同步      →  scripts/setup-time.sh    （chrony / ntpdate）
⑤ JDK 安装      →  scripts/setup-jdk.sh     （三节点一致）
⑥ 安装 Hadoop   →  scripts/install-hadoop.sh（解压 + 下发 conf/ 配置）
⑦ 格式化        →  hdfs namenode -format    （仅首次，主节点执行）
⑧ 启动集群      →  scripts/start-cluster.sh
⑨ 功能验证      →  scripts/verify-cluster.sh
⑩ 运维验证      →  见 docs/04-运维验证.md
⑪ 拓展任务      →  见 docs/06-拓展任务.md（可选）
⑫ 写报告 + 交证据 → REPORT.md + evidence/
```

> **幂等性说明**：所有 `setup-*.sh` 脚本均可重复执行，内部对"已安装/已配置"做了判断，不会重复写入或破坏现有配置。`hdfs namenode -format` 是唯一**不可重复**的操作——重复执行会清空元数据，脚本里做了保护。

---

## 5. 部署命令速查

在三节点均可连通、`env.sh` 已按实际环境修改后，在**主节点**依次执行：

```bash
cd hadoop-cluster/scripts
source env.sh                 # 载入参数

bash setup-hosts.sh           # ① 主机名 + hosts（需 root）
bash setup-ssh.sh             # ② SSH 免密（输入一次各节点密码）
bash setup-time.sh            # ③ 时间同步（需 root）
bash setup-jdk.sh             # ④ JDK（需 root）
bash install-hadoop.sh        # ⑤ 安装 Hadoop + 下发配置
hdfs namenode -format         # ⑥ 格式化（仅首次！）
bash start-cluster.sh         # ⑦ 启动
bash verify-cluster.sh        # ⑧ 验证
```

---

## 6. 验证清单（对应考核五项）

| 项 | 验证动作 | 通过标准 | 证据目录 |
| --- | --- | --- | --- |
| 环境与规划 | `hostnamectl`、`cat /etc/hosts`、`java -version`、`date` | 主机名正确、hosts 互通、JDK 一致、时间同步 | `evidence/01-env/` |
| Hadoop 配置 | `cat $HADOOP_HOME/etc/hadoop/*.xml` | 四 xml + env + workers 逐项到位 | `evidence/02-config/` |
| 启动与功能 | `jps`、HDFS 读写、`wordcount`、Web UI | 进程齐全、读写成功、作业完成、UI 可访问 | `evidence/03-verify/` |
| 运维验证 | `hdfs fsck /`、`kill DataNode`、checkpoint | 副本 3、宕机后补齐、edits/fsimage 合并 | `evidence/04-ops/` |
| 报告与工程 | 本报告、脚本幂等测试、Git 提交记录 | 闭环书写、脚本可重跑、仓库可访问 | `evidence/` + Git |

**Web UI 地址**（替换为你的主节点 IP）：
- HDFS NameNode: `http://192.168.56.101:9870`
- YARN ResourceManager: `http://192.168.56.101:8088`
- JobHistoryServer: `http://192.168.56.101:19888`

---

## 7. Git 提交与协作

```bash
git init
git add .
git commit -m "feat: hadoop 3-node cluster bootstrap"
git remote add origin <你的仓库地址>
git push -u origin main
```

- 仓库可公开或开源；**闭源仓库须将教师 Git 账号添加为观察者（只读）**。
- 根目录保留本 `README.md`，说明技术栈、环境、部署命令与验证清单。
- **禁止提交密钥与真实凭据**（见 `.gitignore`）。

---

## 8. 常见问题

| 现象 | 原因 | 处理 |
| --- | --- | --- |
| `jps` 看不到 DataNode | `workers` 配置错误 / SSH 免密未生效 | 检查 `workers` 内容，重跑 `setup-ssh.sh` |
| NameNode 起不来 | 未格式化或 `dfs.namenode.name.dir` 权限不足 | 首次需 format；检查目录属主为 `hadoop` |
| DataNode 起不来 | `clusterID` 与 NameNode 不一致 | 删除 DataNode 的 `data/` 后重启（会丢数据） |
| Web UI 打不开 | 防火墙未放行端口 | `firewall-cmd --add-port=9870/tcp --permanent` |
| 时间不同步导致 YARN 异常 | 节点时钟偏差过大 | 重跑 `setup-time.sh`，确认 chronyd 正常 |
| `Permission denied` 写 HDFS | 目录属主不对 | `hdfs dfs -chown hadoop:hadoop /路径` |

> 更多排错见 `docs/` 各章节末尾的"常见问题"小节。
