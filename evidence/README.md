# 过程证据包 · 组织与命名规范

> 截图是考核硬指标：**不接受无上下文的孤立截图**。请严格按下列规范存放与命名。

## 目录结构（按任务分目录）

```
evidence/
├── 01-env/        # 环境与规划：主机名、hosts、SSH、时间、JDK、角色规划
├── 02-config/     # Hadoop 配置：四 xml + env + workers 的 cat 输出
├── 03-verify/     # 功能验证：jps、HDFS 读写、MapReduce、Web UI
├── 04-ops/        # 运维验证：fsck 副本3、DataNode 宕机补齐、edits/fsimage
├── 05-extend/     # 拓展任务：HA / 容器化 / Ambari / 工程化
├── step-git-log.png       # Git 提交记录
└── step-git-repo.png      # 仓库页面
```

## 命名规范

格式：`step<步骤号>-<动作>-<节点名>.png`

示例：
- `step1-jps-hadoop1.png` —— 主节点 jps 进程
- `step2-after-kill-2rep.png` —— 杀 DataNode 后副本降到 2
- `step4-namenode-ui.png` —— NameNode Web UI

## 每张截图必须包含

1. **完整命令**：终端里能看到你敲的命令本身，不只是结果。
2. **主机名**：用 `echo $(hostname)` 或带主机名的提示符，证明在哪个节点操作。
3. **关键回显**：保留成功/失败的关键输出行（如 `Status: HEALTHY`、`active`）。
4. **时间信息**（建议）：`date` 输出，证明操作时序。

## 截图与报告对应

- 截图在报告中按 `图X-Y` 编号引用（见 `REPORT.md` 附录 B 截图索引）。
- 报告里每张图下方要有说明文字，解释这张图证明了什么。

## 反例（会被扣分）

- 只有一行输出、没有命令和主机名的截图。
- 与报告步骤对不上的截图。
- 命名随意（如 `微信图片_xxx.png`）、未分目录的截图。
