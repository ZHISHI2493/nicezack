# ============================================================
# 01-gen-keys.ps1 —— 在宿主机生成集群专用 SSH 密钥对
# 用途：注入三台虚机实现免密登录（考核 SSH 免密项）
# 生成的私钥仅用于本集群，不提交到公开仓库（.gitignore 已排除 keys/）
# ============================================================
$ErrorActionPreference = "Stop"
$keyDir = Join-Path $PSScriptRoot "..\vagrant\keys"
$keyPath = Join-Path $keyDir "id_rsa"

New-Item -ItemType Directory -Force -Path $keyDir | Out-Null

if (Test-Path $keyPath) {
    Write-Host "[INFO] 密钥已存在，跳过生成：$keyPath" -ForegroundColor Yellow
} else {
    Write-Host "[INFO] 生成集群 SSH 密钥对..." -ForegroundColor Cyan
    # 优先用 OpenSSH 的 ssh-keygen（Win10/11 自带）
    $sshKeygen = "ssh-keygen.exe"
    if (Get-Command ssh-keygen -ErrorAction SilentlyContinue) {
        & ssh-keygen -t rsa -b 2048 -N '""' -f $keyPath -q
        Write-Host "[OK] 密钥已生成：$keyPath" -ForegroundColor Green
    } else {
        Write-Host "[ERROR] 未找到 ssh-keygen，请启用 Windows OpenSSH 客户端功能。" -ForegroundColor Red
        Write-Host "        设置 → 应用 → 可选功能 → 添加功能 → OpenSSH 客户端" -ForegroundColor Red
        exit 1
    }
}
Write-Host "[INFO] 公钥位置：$(Join-Path $keyDir 'id_rsa.pub')" -ForegroundColor Cyan
