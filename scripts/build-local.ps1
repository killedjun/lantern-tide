# 本机只做「改完能不能跑」，不负责出安装包。
# 出包一律交给 .github/workflows/release.yml，本机不装 Inno Setup、不碰证书。
#
# 用法：在项目根目录的 PowerShell 里执行  .\scripts\build-local.ps1
#       加 -NoLaunch 则只编译不启动游戏

param([switch]$NoLaunch)

$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')

Write-Host '==> 生成图标/版本资源' -ForegroundColor Cyan
go generate ./...
if ($LASTEXITCODE -ne 0) { throw 'go generate 失败' }

Write-Host '==> 跑测试' -ForegroundColor Cyan
go test ./...
if ($LASTEXITCODE -ne 0) { throw '测试没过，别打 tag' }

# Win11 原生 go build 本来就出 PE；显式写死是为了防止
# 从 WSL / Git Bash 里误继承到 GOOS=linux
$env:CGO_ENABLED = '0'
$env:GOOS        = 'windows'
$env:GOARCH      = 'amd64'

Write-Host '==> 编译' -ForegroundColor Cyan
New-Item -ItemType Directory -Force dist | Out-Null
go build -trimpath -ldflags '-s -w -H=windowsgui' -o dist\LanternTide.exe .\cmd\game
if ($LASTEXITCODE -ne 0) { throw '编译失败' }

# 演练用的最小项目没有 assets/，有就拷、没有就跳过（与 CI 保持一致）
if (Test-Path assets) { Copy-Item -Recurse -Force assets dist\assets }
$sizeMb = [math]::Round((Get-Item dist\LanternTide.exe).Length / 1MB, 1)
Write-Host "==> OK: dist\LanternTide.exe（$sizeMb MB）" -ForegroundColor Green

if (-not $NoLaunch) {
  Write-Host '==> 启动游戏做肉眼验收（关掉窗口即继续）' -ForegroundColor Cyan
  Start-Process .\dist\LanternTide.exe
}

Write-Host ''
Write-Host '确认没问题后：' -ForegroundColor Yellow
Write-Host '  git add . && git commit -m "..." && git tag -a v0.1.0 -m "..." && git push origin v0.1.0'
