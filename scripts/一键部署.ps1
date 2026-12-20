# ============================================================
# 一键部署.ps1 —— Windows 宿主机主入口（普通权限运行即可）
# 流程：检测环境 → 按需提权安装 VirtualBox/Vagrant → 生成密钥 → vagrant up
# 说明：安装软件会弹 UAC 授权窗口，请点"是";若提示需重启，请重启后重跑本脚本。
# ============================================================
$ErrorActionPreference = "Stop"
$projectRoot = Split-Path -Parent $PSScriptRoot
$installers = Join-Path $projectRoot "installers"

function Write-Step($msg) { Write-Host "`n=== $msg ===" -ForegroundColor Cyan }
function Write-Ok($msg)   { Write-Host "[OK] $msg" -ForegroundColor Green }
function Write-Warn2($msg){ Write-Host "[注意] $msg" -ForegroundColor Yellow }
function Write-Err($msg)  { Write-Host "[错误] $msg" -ForegroundColor Red }

Write-Host "Hadoop 三节点集群 · 一键部署（VirtualBox + Vagrant）" -ForegroundColor Cyan

# ---------- 0) 检测 CPU 虚拟化 ----------
Write-Step "检测 CPU 硬件虚拟化"
$virt = Get-CimInstance Win32_Processor | Select-Object -First 1 -ExpandProperty VirtualizationFirmwareEnabled
if ($virt -eq $false) {
    Write-Err "CPU 虚拟化未在 BIOS 中开启！VirtualBox 无法运行 64 位虚拟机。"
    Write-Warn2 "你的机型：华硕 TUF Gaming A16 (AMD)。请重启电脑，开机时按 F2 进 BIOS："
    Write-Warn2 "  Advanced（高级） → CPU Configuration → SVM Mode → 设为 Enabled"
    Write-Warn2 "  保存重启后，再重新运行本脚本。"
    Write-Warn2 "（详细图文步骤见 部署指引.md 第 2 节）"
    exit 1
} else {
    Write-Ok "CPU 虚拟化已开启"
}

# ---------- 1) 检测/安装 VirtualBox ----------
Write-Step "检测 VirtualBox"
$vbox = Get-Command "VBoxManage.exe" -ErrorAction SilentlyContinue
if (-not $vbox) {
    $vboxExe = Get-ChildItem "C:\Program Files\Oracle\VirtualBox\VBoxManage.exe" -ErrorAction SilentlyContinue
    if ($vboxExe) { $vbox = $vboxExe }
}
if ($vbox) {
    Write-Ok "VirtualBox 已安装"
} else {
    $vboxInstaller = Join-Path $installers "VirtualBox-7.2.24-175303-Win.exe"
    if (-not (Test-Path $vboxInstaller)) {
        Write-Err "未找到 VirtualBox 安装包：$vboxInstaller"
        Write-Warn2 "请确认 installers/ 目录中安装包已下载完整。"
        exit 1
    }
    Write-Warn2 "即将安装 VirtualBox，会弹出 UAC 授权窗口，请点'是'。"
    Write-Warn2 "安装程序内如出现驱动安装提示，请一律允许。"
    $env:VBOX_INSTALL_ACCEPT_LICENSE = "1"
    $p = Start-Process -FilePath $vboxInstaller -ArgumentList "--silent","--ignore-reboot","--no-license" -Verb RunAs -Wait -PassThru
    Write-Ok "VirtualBox 安装结束（退出码 $($p.ExitCode)）。若提示需重启，请重启后重跑本脚本。"
}

# ---------- 2) 检测/安装 Vagrant ----------
Write-Step "检测 Vagrant"
$vagrantCmd = Get-Command "vagrant.exe" -ErrorAction SilentlyContinue
if (-not $vagrantCmd) {
    $vagrantExe = Get-ChildItem "C:\Program Files\Vagrant\bin\vagrant.exe" -ErrorAction SilentlyContinue
    if ($vagrantExe) { $vagrantCmd = $vagrantExe }
}
if ($vagrantCmd) {
    Write-Ok "Vagrant 已安装：$($vagrantCmd.Source)"
} else {
    $vagrantMsi = Join-Path $installers "vagrant_2.4.9_windows_amd64.msi"
    if (-not (Test-Path $vagrantMsi)) {
        Write-Err "未找到 Vagrant 安装包：$vagrantMsi"
        exit 1
    }
    Write-Warn2 "即将安装 Vagrant，会弹出 UAC 授权窗口，请点'是'。"
    $p = Start-Process -FilePath "msiexec.exe" -ArgumentList "/i","`"$vagrantMsi`"","/qn","/norestart" -Verb RunAs -Wait -PassThru
    Write-Ok "Vagrant 安装结束（退出码 $($p.ExitCode)）。"
}

# ---------- 3) 生成 SSH 密钥 ----------
Write-Step "生成集群 SSH 密钥"
& (Join-Path $PSScriptRoot "01-gen-keys.ps1")
if ($LASTEXITCODE -and $LASTEXITCODE -ne 0) { Write-Err "密钥生成失败"; exit 1 }

# ---------- 4) 定位 vagrant 可执行文件 ----------
$vagrantBin = "vagrant"
if (-not (Get-Command vagrant -ErrorAction SilentlyContinue)) {
    if (Test-Path "C:\Program Files\Vagrant\bin\vagrant.exe") {
        $vagrantBin = "C:\Program Files\Vagrant\bin\vagrant.exe"
    } else {
        Write-Err "找不到 vagrant.exe，可能是安装后 PATH 未刷新。"
        Write-Warn2 "请重启终端或重启电脑后重跑本脚本。"
        exit 1
    }
}

# ---------- 5) 检查 Hadoop 安装包 ----------
Write-Step "检查 Hadoop 安装包"
$hadoopTar = Join-Path $installers "hadoop-3.3.6.tar.gz"
if ((-not (Test-Path $hadoopTar)) -or ((Get-Item $hadoopTar).Length -lt 100MB)) {
    Write-Err "Hadoop 安装包缺失或不完整：$hadoopTar"
    Write-Warn2 "请稍候让后台下载完成，或手动下载到 installers/ 目录后重跑。"
    exit 1
}
Write-Ok "Hadoop 安装包就绪：$([math]::Round((Get-Item $hadoopTar).Length/1MB,0)) MB"

# ---------- 6) 启动集群 ----------
Write-Step "启动三节点集群（vagrant up）"
Write-Warn2 "首次启动需下载 Ubuntu box（约 600MB）并安装三台虚拟机，耗时 15-40 分钟，请耐心等待。"
Set-Location $projectRoot
& $vagrantBin up
if ($LASTEXITCODE -ne 0) {
    Write-Err "vagrant up 失败，请查看上方错误信息，或参考 部署指引.md 常见问题。"
    exit 1
}

Write-Step "集群状态"
& $vagrantBin status

Write-Host "`n========================================" -ForegroundColor Green
Write-Host " 部署完成！Web UI（宿主机浏览器打开）：" -ForegroundColor Green
Write-Host "   HDFS:     http://192.168.56.101:9870" -ForegroundColor Green
Write-Host "   YARN:     http://192.168.56.101:8088" -ForegroundColor Green
Write-Host "   History:  http://192.168.56.101:19888" -ForegroundColor Green
Write-Host " 后续操作见 部署指引.md 与 README.md" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
