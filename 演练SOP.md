# 端到端演练 SOP：从 Web UI 第一条任务到交付文档

目标：用一个零依赖 Win32 弹窗小程序，把
**浏览器发任务 → 本机验证 → 打 tag → CI 出包 → 下载验收 → WorkBuddy 出交付文档**
完整跑一遍。全程不需要 Ebitengine、不需要美术资源、不需要代码签名证书。

演练版本 `v0.1.0`，不要占用正式的 `v1.2.0`。

---

## 0. 前提（一次性确认）

| 项 | 状态 |
|---|---|
| Win11 装了 Go（1.22+ 即可，真项目再按引擎升 1.25）、Git for Windows | 本机 `go version` 有输出 |
| GitHub 账号、仓库 | 本步创建 |
| CodeBuddy CLI + Web UI | 已可用，`127.0.0.1:7890` 能打开 |
| `CODEBUDDY_API_KEY` 已 `setx` 持久化 | 重开终端后 CLI 仍不弹登录 |
| WorkBuddy Pro | 已有，本步只用于最后一层 |

**最容易漏的一步：daemon 的工作目录。** Web UI 的工作区是 daemon 启动时的 cwd。
如果之前是在 `C:\Users\你` 下起的（Agent View 标题会显示 `· ~ ·`），
必须重启 daemon 让它落在项目目录里：

```powershell
codebuddy daemon stop
mkdir D:\dev\lantern-tide -Force
cd D:\dev\lantern-tide
codebuddy daemon start --port 7890
```

重启后终端会打印新的访问密码和带密码链接；用它重开一次浏览器并存书签
（登录后 Cookie 有效 30 天，之后直接点书签即可）。
不想重启的话，也可以在 Web UI 底部工具栏用「添加工作目录」把项目目录加入范围，
但重启最不容易出歧义。

---

## 1. 建仓库

把本包解压到 `D:\dev\lantern-tide`，然后：

```powershell
cd D:\dev\lantern-tide
git init
git add .
git commit -m "chore: 发版演练仓库初始化"
```

**有 GitHub CLI**（`gh --version` 有输出）：

```powershell
gh auth status          # 没登录先 gh auth login
gh repo create lantern-tide --public --source=. --push
```

**没有 gh**：在 GitHub 网页建一个空仓库（不要勾 README / .gitignore），然后：

```powershell
git remote add origin https://github.com/你的用户名/lantern-tide.git
git branch -M main
git push -u origin main
```

最后去 `Settings → Actions → General → Workflow permissions`
勾选 **Read and write permissions**（否则最后 `gh release create` 会 403）。

---

## 2. Web UI 里发第一条任务（本步的主角）

浏览器打开 `http://127.0.0.1:7890`，确认底部工作目录是 `D:\dev\lantern-tide`。
模型建议选 `gpt-6.1-sol`（1.33x）或 `gpt-6-luna`（0.07x）起步，
权限保持默认。把下面这段**整段**粘进输入框：

> 这是《潮汐灯塔》发版演练仓库，工作目录是 D:\dev\lantern-tide。
> 请只修改 `cmd/game/main.go`，完成一件事：
> 把现在的单个「确定」弹窗改成带「是 / 否」的询问框（`MB_YESNO | MB_ICONINFORMATION` = `0x4 | 0x40`），
> 文案里加一句「是否查看发版链路说明？」；
> 用户点「是」（`IDYES = 6`）时再弹一个信息框，列出四步：编译、打包、安装烟测、创建 Release；
> 点「否」直接退出。
> 约束：
> 1. 只改 `cmd/game/main.go`，**不要动** `.github/`、`installer/`、`scripts/`、`go.mod` 和三个 md/txt 文档；
> 2. 不要新增第三方依赖，继续只用标准库 `syscall`；
> 3. 改完在项目根目录执行 `go build -o dist\LanternTide.exe .\cmd\game` 验证能编译；
> 4. 不要 `git commit`，改完把改动点列给我。
> 完成后告诉我编译是否通过。

**这一步在验证什么**：Web UI 能读文件、能改文件、能跑命令、
模型池里选的 GPT 真的在干活，而不是只在聊天框里回一段文字。

改完在 Web UI 里看工具执行记录，再回 PowerShell 复核：

```powershell
git diff -- cmd/game/main.go
```

确认只有这一个文件被改。

---

## 3. 本机验证（不负责出包）

```powershell
.\scripts\build-local.ps1 -NoLaunch
.\dist\LanternTide.exe
```

应该弹出「是 / 否」询问框，点「是」再弹出四步说明。
`-NoLaunch` 表示脚本只编译不自动启动，你自己双击验收。

这一步只回答「这版能不能跑」，**不装 Inno Setup、不产安装包**。

---

## 4. 打 tag，把活交给 CI

```powershell
git add .
git commit -m "feat: 弹窗改为询问框并补充发版链路说明"
git tag -a v0.1.0 -m "v0.1.0 发版链路演练"
git push origin v0.1.0
```

只想试跑、不想建 Release：Actions 页面点
`windows-release → Run workflow`，版本号填 `0.1.0`，只出 Artifact。

---

## 5. 看 CI 跑（`windows-latest`，约 3–6 分钟）

依次看这 14 步有没有全绿：

1. checkout / setup-go 1.25
2. 解析版本号 `v0.1.0 → 0.1.0`
3. `go generate`（本项目无指令，是 no-op）→ `go test` → `go build -H=windowsgui`
4. 组装 `dist/`：主 exe + LICENSE + README + CHANGELOG（**本次没有 assets，已自动跳过**）
5. 检查签名证书 → 没配 secrets，**签名两步自动跳过**
6. `choco install innosetup` → ISCC 编安装包（**本次没有 icon.ico，图标行自动跳过**）
7. `/VERYSILENT` 真装一遍，核对主程序与 LICENSE，再静默卸载
8. 生成 `SHA256SUMS.txt` → 上传 Artifact
9. `gh release create --generate-notes`，把安装包 + 校验清单挂到 Release

> 这四处「自动跳过」正是本次演练的价值：正式脚手架在没有资源、没有图标、
> 没有证书的最小项目上也能跑通，不用为演练另写一套工作流。

---

## 6. 下载与真机验收

从 Releases 页下载 `LanternTide-setup-0.1.0.exe` 与 `SHA256SUMS.txt`：

```powershell
Get-FileHash .\LanternTide-setup-0.1.0.exe -Algorithm SHA256  # 对上清单
```

双击安装 → 开始菜单启动 → 应弹出询问框 → 点「是」看到四步说明 →
控制面板卸载。未签名包会撞 SmartScreen「未知发布者」，点「更多信息 → 仍要运行」即可。

**别用正式版本号**：本次装的是 v0.1.0，将来 v1.2.0 会正常覆盖升级——
这恰好验证了 `setup.iss` 里 `AppId` 稳定这条设计，不是 bug。

---

## 7. WorkBuddy 出交付文档

把安装包 + `SHA256SUMS.txt` + `CHANGELOG.md` + `README.md` 放进固定工作空间：

```
C:\Users\你\buddy-inbox\release-0.1.0\
```

WorkBuddy 新建任务，工作空间选死这个目录，模式 Craft，整段粘贴：

> 这是《潮汐灯塔》v0.1.0 的发版演练产物。工作空间里有 `LanternTide-setup-0.1.0.exe`、`SHA256SUMS.txt`、`CHANGELOG.md`、`README.md`。
> 请产出四样东西：
> 1. `ReleaseNotes-0.1.0.md`：面向玩家，把 CHANGELOG 的技术条目翻成人话，写明「需要 Windows 10/11 64 位」「本版本为发版演练，不含游戏内容」「卸载不会删除用户数据」；
> 2. `安装说明.txt`：给非技术玩家，含 SmartScreen「未知发布者」提示如何处理；
> 3. 校验 `SHA256SUMS.txt` 与安装包实际哈希是否一致，不一致要明确报出来；
> 4. 把安装包 + 两份文档 + 校验文件打包成 `LanternTide-0.1.0-win64.zip`。
> 完成后列出四份产物，不要改动 exe 本身。

它调脚本算哈希时默认权限会停下来问一次，点确认即可——别开「允许完全访问」。

---

## 验收清单（全打勾才算跑通）

| # | 检查点 | 怎么看 |
|---|---|---|
| 1 | Web UI 用国际完整模型池 | 设置页能选到 GPT 具名型号 |
| 2 | Agent 真的改了文件 | `git diff -- cmd/game/main.go` 有内容，且只有这一个文件 |
| 3 | 本机程序能跑 | 弹出「是/否」框 → 点「是」出四步说明 |
| 4 | tag 触发 CI | Actions 里出现 `windows-release` 运行记录 |
| 5 | 安装包产出 | Release 里有 `LanternTide-setup-0.1.0.exe` |
| 6 | 烟测通过 | 「安装烟测」那一步绿，说明包里确实有主程序 |
| 7 | 校验值一致 | `Get-FileHash` 对上 `SHA256SUMS.txt` |
| 8 | 交付文档产出 | WorkBuddy 列出 4 份产物 |

---

## 演练失败对照

| 现象 | 原因 / 处理 |
|---|---|
| Web UI 工作目录不对、Agent 找不到文件 | daemon 是在 `~` 下启的；按第 0 步 `cd` 到项目目录重启 |
| `go: command not found` | 本机没装 Go，装完重开终端 |
| `go build` 报 `missing go.sum entry` | 本项目零依赖，不该出现；检查 `go.mod` 是否被改过 |
| `Copy-Item` 报 assets 不存在 | 已做容错；若仍报错说明用了旧版工作流 |
| ISCC 报找不到 `icon.ico` | 已用 `#ifexist` 容错；检查 `setup.iss` 是否为新版 |
| `gh release create` 403 | 仓库 Workflow permissions 没开 Read and write |
| Release 已存在 | 换版本号，或删掉旧 Release 再推 |
| 下载被 SmartScreen 拦 | 未签名包的正常表现，本次演练不配证书 |

---

## 跑通之后

删掉演示用的 `演练SOP.md`（或留着当回归测试清单），把 `cmd/game/main.go`
换成真正的游戏入口，补 `assets/` 与 `assets/icon.ico`，按引擎要求升 Go 版本。
`.github/workflows/release.yml`、`installer/setup.iss`、`scripts/` 全部原样复用，
一条命令都不用改。

**边界照旧划在产物上**：代码侧只交付构建产物，文档侧只读不写源码。
