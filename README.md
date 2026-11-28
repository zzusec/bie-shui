# 别睡

一个原生 macOS 小工具：让 MacBook 在合盖后继续运行指定时间，适合等待下载、脚本、编译或远程任务完成。

![平台](https://img.shields.io/badge/platform-macOS%2014%2B-000000?logo=apple&logoColor=white)
![Swift](https://img.shields.io/badge/Swift-6.0%2B-F05138?logo=swift&logoColor=white)

## 功能

- 合盖后继续运行：通过 `pmset -a disablesleep 1` 临时阻止合盖睡眠。
- **Touch ID 指纹验证与低频免打扰**：
  - **Touch ID（12 小时免重复，默认）**：开启时使用系统原生 Touch ID（或 Apple Watch / 系统密码）验证，验证通过后 **12 小时内再次开启免重复验证**。
  - **免验证直启**：一键切换后，开启与恢复全程 **0 次弹窗**。
  - **恢复合盖休眠零验证**：无论是到期自动恢复还是手动点击“立即恢复合盖休眠”，均无需任何密码或指纹验证。
- 预设时长：1、2、4、8 小时；自定义支持**分钟**（1–1440 分钟）与**小时**（最长 24 小时）自由切换。
- 自动恢复：到期自动执行 `pmset -a disablesleep 0`，恢复原有合盖睡眠行为。
- 状态与倒计时：极简无标题栏窗口与圆环进度表盘，直白提示「这段时间内合盖不会休眠 / 时间结束后合盖会自动恢复休眠」，支持 `1h / 2h / 4h / 8h / 自定` 胶囊切换，启动验证策略收纳于右上角齿轮菜单。
- 窗口激活自动同步状态，未开启防休眠时退出零确认弹窗。

## 使用前须知

> [!WARNING]
> 合盖持续运行会产生热量。请连接电源、将电脑放在通风且坚硬的表面上；**不要将合盖运行的电脑放进背包或密闭空间**。

- 首次在新设备上使用时，仅需**一次性**写入底层电源管理白名单（应用内点击「一键启用」或首次直接点击开始会自动引导完成，也可运行 `./Scripts/install-passwordless.zsh`）。
- 底层白名单仅按字面量匹配以下两条命令，无法借此执行任何其他特权指令：

  ```text
  /usr/bin/pmset -a disablesleep 1
  /usr/bin/pmset -a disablesleep 0
  ```

- 撤销底层白名单：`./Scripts/install-passwordless.zsh --uninstall`（或手动 `sudo rm /etc/sudoers.d/lidawake`）。
- 若极端情况下需在终端手动恢复合盖睡眠：

  ```zsh
  sudo pmset -a disablesleep 0
  ```

## 构建与安装

### 要求

- macOS 14 或更高版本
- Xcode，或已安装 Swift 工具链

### 生成 `.app` 并安装到 `/Applications`

```zsh
cd bie-shui
./Scripts/build-app.zsh --install
```

若仅构建不覆盖 `/Applications/别睡.app`：

```zsh
./Scripts/build-app.zsh
```

构建完成后的应用位于 `dist/别睡.app`（已包含完整 Bundle 签名，确保系统 Touch ID 弹窗正常识别应用名称与图标）。

### 开发模式

```zsh
swift run
```

## 项目结构

```text
Assets/                          应用图标资源
Scripts/build-app.zsh            构建、签名并可选安装 macOS 应用
Scripts/generate-icon.swift      生成图标 PNG 的辅助脚本
Scripts/install-passwordless.zsh 一次性启用/移除底层 sudoers 白名单
Sources/LidAwake/                SwiftUI 与 LocalAuthentication 应用源码
Package.swift                    Swift Package 配置
```

## 工作原理

1. 应用通过只读命令 `sudo -n -l` 检测 `/etc/sudoers.d/lidawake` 白名单是否就绪，探测过程无任何电源写入副作用。
2. 在默认“Touch ID（12h 免重复）”模式下，应用通过 `LocalAuthentication`（`LAContext`）拉起原生 Touch ID 验证，成功后缓存 12 小时有效期，并调用 `sudo -n /usr/bin/pmset -a disablesleep 1` 暂停合盖睡眠。
3. 同时在用户态启动 `/usr/bin/caffeinate -i -s -t <秒数>` 后台防休眠定时进程（同步持有 `PreventUserIdleSystemSleep` 与 `PreventSystemSleep` 断言，防止电池供电合盖后因系统空闲休眠导致后台网络或代理断开），并在 `~/Library/Application Support/LidAwake/` 记录定时标识与进程 PID；应用退出后仍继续生效。
4. 到期或手动点击“立即恢复合盖休眠”时，无需再次验证，立即回收后台 `caffeinate` 进程并恢复 `pmset -a disablesleep 0`。

## 许可证

暂未指定许可证。若你准备公开复用或接受贡献，建议在发布前补充适合的 `LICENSE` 文件。
