# 别睡

原生 macOS 合盖防休眠工具：合盖后保持运行指定时长，到期自动恢复休眠。

![平台](https://img.shields.io/badge/platform-macOS%2014%2B-000000?logo=apple&logoColor=white)
![Swift](https://img.shields.io/badge/Swift-6.0%2B-F05138?logo=swift&logoColor=white)

## 特性

- **定时防休眠**：通过 `pmset -a disablesleep 1` 阻止合盖睡眠，到期自动执行 `pmset -a disablesleep 0` 恢复。
- **Touch ID 与免打扰**：
  - **Touch ID（12h 免重复，默认）**：验证一次后 12 小时内免重复验证。
  - **免验证**：开启与恢复全程零弹窗。
  - **恢复零验证**：到期或点击「恢复休眠」无需验证。
- **灵活时长**：预设 `1h / 2h / 4h / 8h`，自定义支持 `1–1440` 分钟或 `0.1–24` 小时。
- **后台防断网与毫秒级休眠锁自愈**：同步持有 `caffeinate -i -m -s` 断言，通过 `/Library/Preferences` 文件事件监听与后台 1 秒巡检双重守护 `SleepDisabled 1`（防止 `AlDente` 等外部电源管理软件在合盖电池看门狗、唤醒或切换电源时将 `disablesleep` 重置为 `0`）；退出或重开窗口均通过 `timer-state.json` 自动恢复实时倒计时。

## 安全须知

> [!WARNING]
> 合盖运行会产生热量。请保持通风散热，**切勿将运行中的电脑放入背包或密闭空间**。

- 首次使用仅需完成一次底层白名单授权（点击「完成首次授权」或运行 `./Scripts/install-passwordless.zsh`），仅放行以下两条字面量命令：

  ```text
  /usr/bin/pmset -a disablesleep 1
  /usr/bin/pmset -a disablesleep 0
  ```

- 撤销授权：`./Scripts/install-passwordless.zsh --uninstall`
- 终端手动恢复休眠：`sudo pmset -a disablesleep 0`

## 构建与安装

环境要求：macOS 14+、Xcode 或 Swift 工具链。

```zsh
./Scripts/build-app.zsh --install   # 构建签名并安装至 /Applications/别睡.app
./Scripts/build-app.zsh             # 仅构建至 dist/别睡.app
swift run                           # 开发调试运行
```

## 项目结构

```text
Assets/                          应用图标资源
Scripts/build-app.zsh            构建、签名与安装脚本
Scripts/generate-icon.swift      图标生成脚本
Scripts/install-passwordless.zsh 启用或移除 sudoers 白名单
Sources/LidAwake/                SwiftUI 与 LocalAuthentication 源码
Package.swift                    Swift Package 配置
```

## 工作原理

1. 通过只读命令 `sudo -n -l` 检测 `/etc/sudoers.d/lidawake` 白名单状态。
2. 按需通过 `LocalAuthentication` 完成 Touch ID 验证（缓存 12 小时），执行 `sudo -n /usr/bin/pmset -a disablesleep 1`。
3. 启动 `/usr/bin/caffeinate -i -m -s -t <秒数>` 与后台自愈守护进程，于 `~/Library/Application Support/LidAwake/` 记录 `timer-state.json`、令牌与精确校验的进程状态，倒计时期间通过文件系统事件监听与 1 秒守护循环实时重申 `disablesleep 1`。
4. 到期或手动点击「恢复休眠」时，终止 `caffeinate` 并执行 `pmset -a disablesleep 0`。
