# 端到端演练 SOP：从 Web UI 第一条任务到交付文档

目标：用一个零依赖 Win32 弹窗小程序，把
**浏览器发任务 → 本机验证 → 打 tag → CI 出包 → 下载验收 → WorkBuddy 出交付文档**
完整跑一遍。全程不需要 Ebitengine、不需要美术资源、不需要代码签名证书。

演练版本 `v0.1.0`，不要占用正式的 `v1.2.0`。

---

## 0. 前提（一次性确认）

| 项 | 状态 |
|---|---|
| Win11 装了 Go（1.22+ 即可，真项目再按引擎升 1.25）、Git for Windows | **先跑下面三条确认** |
| GitHub 账号、仓库 | 本步创建 |
| CodeBuddy CLI + Web UI | 已可用，`127.0.0.1:7890` 能打开 |
| `CODEBUDDY_API_KEY` 已 `setx` 持久化 | 重开终端后 CLI 仍不弹登录 |
| WorkBuddy Pro | 已有，本步只用于最后一层 |

**别跳过这一步**：前面最容易连续翻车的就是「以为装了」。逐行跑：

```powershell
git --version
go version
node --version
```

`git` 报「无法将 git 项识别为 cmdlet」、`go` 报「无法将 go 项识别…」就是没装或没进 PATH。
两条命令一次补齐（winget 在 Win11 一般自带）：

```powershell
winget install --id Git.Git -e --source winget
winget install --id GoLang.Go -e --source winget
```

装完**必须重开一个 PowerShell 窗口**才读得到新的 PATH，回来再跑一次
`git --version` / `go version` 确认。winget 不可用时走手工安装：
Git 去 <https://git-scm.com/download/win>，Go 去 <https://go.dev/dl/> 下 `.msi`，
一路默认即可（Git 安装项保持默认「Git from the command line and also from 3rd-party software」）。

首次提交还要配一次身份（否则 commit 报 `Please tell me who you are`）：

```powershell
git config --global user.name "你的名字"
git config --global user.email "你的邮箱"
```

> **推荐装 GitHub CLI `gh`**（一条 winget 命令），建仓、推送全在终端完成，
> 不用去网页填表；Actions 权限由 workflow 文件自己声明，也不用去设置里开。
> CI 里用的是 runner 自带的 gh 与内置 `secrets.GITHUB_TOKEN`，
> 与本机 gh 是否安装无关——本机装它是为了省掉网页操作，不是链路依赖。
> CodeBuddy CLI 用原生二进制安装器时也不依赖 Node，`node --version` 只为排查
> npm 安装路线，报错不影响本演练。

**最容易漏的两件事：daemon 的工作目录，和它的 PATH 快照。**

Web UI 不是浏览器自己干活，是后台 **daemon 进程**在 spawn 终端跑命令。
Windows 上 PATH 是**进程启动时继承的快照**，winget / MSI 装完 Go、Git、gh
只改注册表里的用户级 PATH，**已经跑着的 daemon 不会自动刷新**。
于是会出现很迷惑的一幕：

> 新开的 PowerShell 里 `go version` 有输出，
> 但 Web UI 里让 Agent 跑 `go build` 报「找不到 go」，
> Agent 再去翻 `C:\Program Files\Go` 又撞上默认权限的「访问拒绝」。

这不是 Go 没装好，也不是代码错了，是 daemon 还活在装 Go 之前的环境里。

同理，Web UI 的工作区是 daemon 启动时的 cwd；如果它是在
`C:\Users\你` 下起的（Agent View 标题会显示 `· ~ ·`），Agent 也找不到项目文件。

**一次重启把两件事都掰正**，关键是：**必须在装完工具链之后新开的那个终端里执行**
（老窗口自己也是旧 PATH，从它启动 daemon 等于白重启）：

```powershell
# 1) 关掉所有旧 PowerShell，新开一个窗口，先确认工具链可见
go version
git --version
gh --version
(Get-Command go).Source          # 记下绝对路径，兜底用

# 2) 就在这个新窗口里停/起 daemon，并 cd 到项目目录
codebuddy daemon stop
cd D:\dev\lantern-tide
codebuddy daemon start --port 7890
```

重启后终端会打印**新的访问密码和带密码链接**，用它重开一次浏览器并存书签
（登录后 Cookie 有效 30 天）。顺手在 Web UI 里**开一个新会话**再重发任务——
旧会话里 Agent 可能还记着「找不到 go」这个结论。

> 兜底：若重启后仍找不到，别让 Agent 去系统目录翻 Go（默认权限会拦），
> 直接在任务里给绝对路径，例如
> `& "C:\Program Files\Go\bin\go.exe" build -o dist\LanternTide.exe .\cmd\game`
> （路径以 `(Get-Command go).Source` 的实际输出为准）。

不想重启的话，工作目录还能在 Web UI 底部工具栏用「添加工作目录」补，
但 **PATH 没有界面开关，只能重启 daemon**。

---

## 1. 建仓库

把本包解压到 `D:\dev\lantern-tide`，然后：

```powershell
cd D:\dev\lantern-tide
git init
git add .
git commit -m "chore: 发版演练仓库初始化"
```

> **PowerShell 写法**：Win11 自带的 Windows PowerShell 5.1 **不支持 `&&`**，
> 上面四行请**逐行敲**；用 `;` 连写也行，但它不检查上一条是否失败。
> 想用 `&&` 请装 PowerShell 7（`winget install Microsoft.PowerShell`）后以 `pwsh` 启动。
>
> **首次 commit 报 `Please tell me who you are`**：
> `git config user.name "你的名字"` 和 `git config user.email "你的邮箱"` 配一次即可。
>
> 仓库已带 `.gitignore`，`dist/`、`.exe`、`.codebuddy/` 不会误提交。

### 推荐路线：gh 一条龙（**不填网页表单**）

**装 gh 并重开终端**（winget 装完不重开读不到 PATH）：

```powershell
winget install --id GitHub.cli -e --source winget
```

关掉 PowerShell，重新打开一个窗口，逐行敲：

```powershell
cd D:\dev\lantern-tide
git log --oneline -1        # 有输出才说明 init/add/commit 已成功
gh --version
gh auth login --web --git-protocol https --scopes "repo,workflow"
```

`gh auth login --web` 会**由命令自动弹出浏览器**让你点一次「Authorize」，
这是 GitHub 账号授权的唯一一次网页动作，不用填任何表单、不用翻设置菜单。
登录后令牌存进 Windows 凭据管理器，之后所有操作都是纯命令。

建仓 + 推本地提交，**一条命令**：

```powershell
gh repo create lantern-tide --public --source=. --push
```

`--source=. --push` = 建远端仓库 + 自动加 `origin` + 推送本地提交，三合一。
仓库名已存在就换一个名字，或先 `gh repo delete <名字>`。

**不用去设置里开 Actions 写权限**：本仓库的
`.github/workflows/release.yml` 已经在 job 级显式声明了

```yaml
permissions:
  contents: write
```

GitHub 的规则是「仓库默认权限 → workflow 文件里的 permissions → job 级 permissions」
逐层计算，工作流里显式申请的权限会覆盖仓库默认（个人仓库默认是 read 也能生效）。
所以 `gh release create` 不会因为默认只读而 403，`gh api` 改仓库设置那一步是多余的。
只有组织级策略显式禁止授予写权限时才会挡，个人账号不会遇到。

> CI 里的 `gh release create` 跑在 GitHub 的 `windows-latest` runner 上，
> 用 runner 自带的 gh 与内置 `secrets.GITHUB_TOKEN`。本机 gh 只是省网页的工具。

### 认证页面打不开怎么办（github.com/login/device 一直转圈）

`gh auth login` **不带 `--web`** 时走设备码流程（Device Flow），终端显示 8 位码、
浏览器打开 `https://github.com/login/device` 输入框。这个页面重度依赖
`github.githubassets.com` 的 JS/CSS，国内直连经常加载不全，于是报
「There was an error while loading. Please reload this page」，刷新多少次都没用。
CLI 能显示出码，说明 gh 到 `api.github.com` 是通的，**卡的是浏览器侧**。

按「省事程度」从上往下试：

**① 换 Web Flow（最可能一下就好）**：确认你跑的是**带 `--web`** 的命令。
`--web` 走 OAuth 授权页 + localhost 回调，不是 device 页：

```powershell
gh auth login --web --git-protocol https --skip-ssh-key --scopes "repo,workflow"
```

**② 用手机输码**：设备码不绑定本机浏览器。终端里那 8 位码，
拿手机（4G / 另一个网络）打开 `github.com/login/device` 输入并授权，
本机 CLI 会自己轮询到结果。零配置，最快。

**③ PAT 完全绕开授权页**（前提：**手头已经有** classic PAT）：

> ⚠️ `ghp_xxxxxxxx` 是**占位符，不是真令牌**。照抄它跑
> `gh repo create` 会直接 `HTTP 401: Bad credentials`。
> PAT 只能从网页生成一次：`Settings → Developer settings →
> Personal access tokens → Tokens (classic) → Generate new token (classic)`，
> 勾 `repo`，生成后立刻复制（关掉弹窗就再也看不到完整值）。
> 没有现成 PAT 的话，「零网页」不成立，回到 ① 或 ② 更快。

拿到真 PAT 后，**先验证再建仓**，别直接跑 repo create：

```powershell
$env:GH_TOKEN = "这里换成真实的 ghp_ 开头完整令牌"
gh auth status                  # 应显示 token 来源为 GH_TOKEN
gh api user --jq .login         # ★ 打印出你的用户名才算令牌有效
gh repo create lantern-tide --public --source=. --push
```

`gh api user` 返回 401 就别往下试了，按下面顺序查：

| 现象 | 处理 |
|---|---|
| 还是 401 | 值是占位符 / 复制少了字符 / 带了空格或引号 / token 已过期或被 revoke |
| `Resource not accessible` | classic PAT 没勾 `repo`；重新生成勾上 |
| fine-grained PAT 报权限不足 | `gh repo create` 建新仓要用 **classic** PAT，别用 fine-grained |
| `gh auth status` 显示的来源不是 GH_TOKEN | 有 `GITHUB_TOKEN` 等冲突变量；`$env:GITHUB_TOKEN = $null` 后重开窗口 |

`GH_TOKEN` 只存在于当前窗口，关掉就没了，比写文件干净；设了它之后 gh
会优先用环境变量里的令牌，不再读凭据管理器，也不开浏览器。
也可用 `gh auth login --with-token < token.txt` 存进凭据管理器。

> 真令牌别贴聊天、别提交仓库、别写进 `.env` 再 push。用完
> `$env:GH_TOKEN = $null` 或直接关窗口即可。

**④ 确实要修网络**：先测一下是哪一段断：

```powershell
curl.exe -I --connect-timeout 8 https://github.com/login/device
curl.exe -I --connect-timeout 8 https://github.githubassets.com
gh auth status
```

有代理软件（Clash / v2rayN 等）时，把「终端」和「浏览器」两侧都配上——
它们读的是不同配置，只配一边就会出现「终端能跑、网页打不开」：

```powershell
# A. 当前窗口：gh / git / curl 都读标准代理环境变量
$env:HTTPS_PROXY = "http://127.0.0.1:7897"
$env:HTTP_PROXY  = "http://127.0.0.1:7897"
$env:NO_PROXY    = "localhost,127.0.0.1"

# B. 永久（用户级，重开终端生效）
[Environment]::SetEnvironmentVariable("HTTPS_PROXY", "http://127.0.0.1:7897", "User")
[Environment]::SetEnvironmentVariable("HTTP_PROXY",  "http://127.0.0.1:7897", "User")
[Environment]::SetEnvironmentVariable("NO_PROXY",    "localhost,127.0.0.1", "User")

# C. Git 单独补一份（有些环境不读环境变量）
git config --global http.proxy  http://127.0.0.1:7897
git config --global https.proxy http://127.0.0.1:7897

# D. 浏览器走系统代理（HKCU，命令行设，不用开设置菜单）
Set-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' `
  -Name ProxyEnable -Value 1
Set-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' `
  -Name ProxyServer -Value '127.0.0.1:7897'

# E. 清 DNS 缓存（顺手，无副作用）
ipconfig /flushdns
```

端口按你代理软件的实际值改：Clash 常见 7890 / 7897，v2rayN 常见 10808 / 10809。
不用代理时把 A~D 清掉：
`$env:HTTPS_PROXY=$null`、`git config --global --unset http.proxy`、
`Set-ItemProperty ... ProxyEnable 0`。

GitHub 官方也把「防火墙/代理阻止」「浏览器未启用 JavaScript」「验证码域名
octocaptcha.com / arkoselabs.com 不通」列为登录页加载失败的常见原因，
所以浏览器里再顺手关一下隐私类插件、确认 JS 开着。

> ⚠️ **端口冲突**：CodeBuddy Web UI 的 daemon 占了 `7890`，而 Clash 默认也是
> `7890`。如果你要开代理软件，把代理端口改成 7897（或把 Web UI 换到 7891），
> 否则两个服务抢同一个端口。上面示例一律用 7897 就是这个原因。

### 可选路线：完全不装 gh（仍需一次登录）

上面 ③ 是「已有 PAT + 装了 gh」的路线。如果连 `gh` 都不想装，纯 git + GCM：

```powershell
git remote add origin https://github.com/你的用户名/lantern-tide.git
git branch -M main
git push -u origin main
```

首次 push 会弹 Git Credential Manager 登录框（或要求输入 PAT 当密码）。
PAT 用 classic 并勾 `repo`（fine-grained token 不能用来创建新仓库）。
`GH_TOKEN` 环境变量只设当前窗口、不落盘；设了它之后 gh 直接用环境变量里的令牌，
不再读凭据管理器，也不开浏览器。

### 兜底路线：完全不装 gh

网页建空仓库（三个 Initialize 勾全不选）→ `git remote add origin <url>` →
`git branch -M main` → `git push -u origin main`。
**不用**去 Settings 开 Actions 权限（workflow 已自声明 `contents: write`）。
首次 push 会弹 Git Credential Manager 登录框。这条只在 winget 不可用时用。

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

> **注意 `dist\`**：Agent 按约束跑过 `go build -o dist\LanternTide.exe`，会生成 `dist\` 目录。
> 仓库里的 `.gitignore` 已经把它排除，所以 `git add .` 不会把 exe 提交进去。
> 若你是最早那版包（没有 `.gitignore`），先补上再 add；已经误提交的用
> `git rm --cached dist\LanternTide.exe` 撤出索引即可。
> `scripts/build-local.ps1` 也已对「没有 assets/」做容错，最小项目能直接跑。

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
| PowerShell 里 `go version` 正常、Web UI 里「找不到 go」/「访问拒绝」 | daemon 是装 Go 之前起的，PATH 是旧快照；按第 0 步**在新开的终端里** `daemon stop` → `cd 项目` → `daemon start`，并开新会话重发任务 |
| `go build` 报 `missing go.sum entry` | 本项目零依赖，不该出现；检查 `go.mod` 是否被改过 |
| `Copy-Item` 报 assets 不存在 | 已做容错；若仍报错说明用了旧版工作流 |
| ISCC 报找不到 `icon.ico` | 已用 `#ifexist` 容错；检查 `setup.iss` 是否为新版 |
| `gh release create` 403 | workflow 里 `permissions: contents: write` 被删了，或组织级策略禁止授予写权限；个人仓库按本包原样不会遇到 |
| `gh auth login` 的 device 页一直加载失败 | 见第 1 步「认证页面打不开怎么办」：换 `--web`、手机输码、PAT 或配代理 |
| `gh repo create` 报 `HTTP 401: Bad credentials` | `$env:GH_TOKEN` 还是占位符 `ghp_xxxxxxxx` 或令牌失效；先 `gh api user --jq .login` 验证 |
| `gh repo create` 报 GraphQL `Resource not accessible` | classic PAT 没勾 `repo`，或误用了 fine-grained PAT |
| Release 已存在 | 换版本号，或删掉旧 Release 再推 |
| 下载被 SmartScreen 拦 | 未签名包的正常表现，本次演练不配证书 |

---

## 跑通之后

删掉演示用的 `演练SOP.md`（或留着当回归测试清单），把 `cmd/game/main.go`
换成真正的游戏入口，补 `assets/` 与 `assets/icon.ico`，按引擎要求升 Go 版本。
`.github/workflows/release.yml`、`installer/setup.iss`、`scripts/` 全部原样复用，
一条命令都不用改。

**边界照旧划在产物上**：代码侧只交付构建产物，文档侧只读不写源码。
