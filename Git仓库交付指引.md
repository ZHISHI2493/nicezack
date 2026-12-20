# Git 仓库交付指引（考核项）

> 考核原文：**项目 Git 仓库（可公开或闭源）；闭源仓库须将教师 Git 账号 `nicezack` 添加为观察者（只读）；根目录含 README.md，说明技术栈、环境、部署命令与验证清单；禁止提交密钥与真实凭据。**

---

## ✅ 已经替你做完的部分（本地）

| 事项 | 状态 | 说明 |
| --- | --- | --- |
| `git init` 初始化仓库 | ✅ 完成 | 仓库已在本目录初始化 |
| 首次提交 | ✅ 完成 | `a26fa6a`，35 个文件、2842 行 |
| README.md 四项内容 | ✅ 达标 | 技术栈/环境 §1、部署命令 §4-5、验证清单 §6 |
| 禁止提交密钥与真实凭据 | ✅ 已加固 | 见下方"安全检查" |
| `.gitattributes` 换行符统一 | ✅ 完成 | 消除 CRLF 警告 |

**安全检查结果**（已逐项确认）：
- SSH 私钥 `vagrant/keys/id_rsa` → 已被 `.gitignore` 排除
- Vagrant 私钥 `.vagrant/*/private_key` → 已被 `.gitignore` 排除
- 1.1GB 安装包 `installers/*.tar.gz / *.msi / *.exe` → 已被排除
- 扫描私钥块 / 明文密码 → 未发现
- 实际入库文件 → 34 个纯配置/脚本/文档/教程，无任何凭据

---

## ⏳ 需要你本人操作的部分（远程，约 5 分钟）

> 这一半需要登录你的 Git 账号，我无法代劳。选一个平台照做即可。

### 第 1 步：在平台上创建空仓库

| 平台 | 入口 | 建库设置 |
| --- | --- | --- |
| **GitHub** | github.com → 右上 `+` → New repository | 仓库名 `nicezack`（或任意）；**可见性**：想公开选 Public（无需加观察者），想闭源选 Private（必须做第 2 步）；**不要**勾选 Initialize with README（本地已有） |
| **Gitee 码云** | gitee.com → 右上 `+` → 新建仓库 | 同上；私有库需做第 2 步 |
| **腾讯 CNB** | cnb.cool → 新建仓库 | 同上 |

> 建议：如果老师只给了账号名没说平台，优先用 **GitHub**（`nicezack` 多为 GitHub 账号）。

### 第 2 步：把老师账号 `nicezack` 加为观察者（只读）——仅闭源库必做

**GitHub**（Private 库）：
1. 进入仓库 → `Settings` → 左侧 `Collaborators` → `Add people`
2. 输入 `nicezack` → 搜索到后选中 → 权限选 **`Read`**（只读/观察者）→ `Add to repository`
3. 等老师账号收到邀请并接受，即成为只读观察者

**Gitee**（私有库）：
1. 仓库 → `管理` → `仓库成员管理` → `添加成员`
2. 输入 `nicezack` → 角色选 **`观察者`**（只读）→ 确定

**腾讯 CNB**：
1. 项目 → `设置` → `成员管理` → 添加成员 → 输入 `nicezack` → 权限选 **`只读`**

> 公开库（Public）任何人可读，**无需**加观察者，跳过此步。

### 第 3 步：把本地仓库推上去

在 PowerShell 进入项目目录，执行（把 `<仓库地址>` 换成第 1 步复制的地址）：

```powershell
cd C:\Users\c.ronaldo\WorkBuddy\2026-12-20-16-01-37\hadoop-cluster
git remote add origin <仓库地址>
git branch -M main
git push -u origin main
```

推送成功标志：终端显示 `main -> main`，刷新网页能看到文件列表。

### 第 4 步：自查三件事

- [ ] 网页上能看到 `README.md`，且含技术栈、环境、部署命令、验证清单
- [ ] 网页文件列表里**没有** `id_rsa`、`private_key`、`.tar.gz`、`.msi`、`.exe`
- [ ] 若是闭源库，`nicezack` 已出现在成员/协作列表且权限为只读

---

## 常见问题

| 现象 | 原因 | 处理 |
| --- | --- | --- |
| `git push` 要输账号密码 | 首次推送需认证 | GitHub 用 Personal Access Token 当密码；Gitee 用账号密码 |
| 提示 `remote origin already exists` | 之前加过 remote | `git remote set-url origin <新地址>` |
| 拒绝 push（protected） | 空仓库未建或分支名不符 | 确认建的是空仓库；`git branch -M main` 后再推 |
| 老师看不到私有库 | 邀请未接受 | 让 nicezack 账号查收邀请邮件/站内信并接受 |

---

## 提交记录（供报告引用）

```
commit a26fa6a
feat: Hadoop 三节点集群部署与运维实践（VirtualBox/Vagrant）
35 files changed, 2842 insertions(+)
```

报告里"报告与工程化"一项可引用此提交哈希与仓库地址作为证据。
