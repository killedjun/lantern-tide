# 更新日志

本文件采用 Keep a Changelog 风格。版本号对应 Git tag（去掉前缀 v）。

## [0.1.0] - 2026-12-04

### 新增

- 建立 Windows 安装包发版链路：GitHub Actions 编译、Inno Setup 打包、静默安装烟测、SHA256 校验、自动创建 Release。
- 加入零外部依赖的 Win32 弹窗主程序，用于端到端验证链路。
- 加入本机验证脚本 `scripts/build-local.ps1`，与出包流程解耦。

### 说明

- 本版本为发版演练，不含游戏内容与美术资源。
- 安装包未做代码签名；下载时可能出现 SmartScreen「未知发布者」提示。
- 卸载不会删除用户数据（存档位于 `%APPDATA%\LanternTide\saves`）。
