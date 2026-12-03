# 潮汐灯塔 LanternTide（发版演练仓库）

这是用来**跑通 Windows 安装包发版链路**的最小仓库，不是正式游戏。

主程序是一个零外部依赖的 Win32 弹窗，只调用 `user32!MessageBoxW`。
它存在的意义是：让「编译 → 打包 → 安装烟测 → 出 Release → 交付文档」这条链
在没有引擎、没有贴图、没有图标、没有代码签名证书的情况下也能完整跑一遍。

## 目录

```
.github/workflows/release.yml   CI 出包（tag 触发）
installer/setup.iss            Inno Setup 脚本
scripts/build-local.ps1        本机验证，不出包
scripts/sign.ps1               可选签名（无 secrets 自动跳过）
cmd/game/main.go              演练主程序
go.mod                        Go 1.22+，零依赖
.gitignore                    排除 dist/ 与本地 CLI 状态
LICENSE / README.md / CHANGELOG.md
演练SOP.md                    本次端到端演练的分步清单
发布流程.md                   正式发版流程速查
```

## 本机验证

```powershell
.\scripts\build-local.ps1 -NoLaunch
.\dist\LanternTide.exe        # 应弹出一个信息窗口
```

## 发版

```powershell
git tag -a v0.1.0 -m "v0.1.0"
git push origin v0.1.0
```

GitHub Actions 的 `windows-latest` runner 会编译、打安装包、静默安装烟测、
算 SHA256，并把 `LanternTide-setup-0.1.0.exe` 挂到 Release 上。

## 换成真游戏时

1. 替换 `cmd/game/main.go`，引入 Ebitengine 等引擎（Go 版本按引擎要求升级）；
2. 补 `assets/` 目录与 `assets/icon.ico`，`setup.iss` 里的图标行会自动生效；
3. 其余脚本、CI、交付流程原样复用。

`AppId` 在 `setup.iss` 里生成过一次就不要改——本次演练装的是 v0.1.0，
将来正式版 v1.2.0 会正常覆盖升级，这正好验证了 AppId 稳定这条设计。
