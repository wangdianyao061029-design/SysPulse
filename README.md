# SysPulse（系统脉搏）— iOS 26+ 纯原生系统状态监控 App

一款 **100% 采用 SwiftUI 系统原生控件与默认样式** 打造的轻量级 iOS 系统状态监控应用。最低支持 **iOS 26.0+**（Xcode 26 SDK 编译），在 iOS 26 上完整呈现系统原生默认外观（含 Liquid Glass 导航/底部 Tab/悬浮窗材质），升级至 **iOS 27 及更高版本**时自动跟随系统新风格；全链路仅使用苹果公开合规 API，**零敏感权限申请、零数据上传**，并支持应用内免重启中英双语切换。

## 核心功能

| 模块 | 实现机制（100% 公开 API） | 页面能力 |
| :--- | :--- | :--- |
| **CPU 核心监控** | Mach `host_processor_info` + `sysctlbyname` (`hw.perflevel*`) | 总占用率、用户态/系统态拆解、60 秒实时波形、分核心柱状图与性能核(P)/能效核(E)标识 |
| **内存监控** | Mach `host_statistics64` (`HOST_VM_INFO64`) + `os_proc_available_memory` | 物理总内存、已用占比、分段彩条与细项拆解（活跃 / 联动 / 压缩 / 缓存 / 空闲 / 应用可用余量） |
| **储存监控** | `URL.resourceValues`（与 iOS 设置口径对齐） | 总容量、已用空间、系统可用空间、立即可用空间、系统可清理缓存估算 |
| **设备、版本与开机时间** | `uname` + `ProcessInfo` + `sysctl` (`kern.boottime` / `kern.osversion`) | 设备营销型号、内部代号、iOS 版本及内部版本号、精确上次开机时间、实时连续运行时长 |
| **发热状态** | `ProcessInfo.processInfo.thermalState` | 正常 / 轻微发热 / 严重发热 / 过热降频四档指示、降频建议与本次会话状态变化日志 |
| **芯片规格** | 内置离线 Apple Silicon JSON 库 + 动态硬件探测兜底 | SoC 芯片型号、制程工艺、指令集架构、CPU/GPU 核数、神经引擎、内存规格 |
| **网速监控** | 零权限 BSD `getifaddrs` (`en*` / `pdp_ip*`) + `NWPathMonitor` | 实时上传/下载速率波形（支持 KB/s 与 Kbps 切换）、通道识别、会话峰值、今日流量及开机累计流量 |
| **桌面小组件（上架版）** | `WidgetKit` (`systemMedium`) + App Group 快照 | 中等尺寸综合概览小组件，展示 CPU、内存、储存与发热状态 |

---

## 双模式工程结构

为了让你在 **没有 Mac 且使用免费 Apple ID** 的情况下也能直接装进真机测试，同时保留日后随时买开发者账号上架 App Store 的能力，工程提供了两份 XcodeGen 配置：

- `project-sideload.yml`：**免费自签测试版**（仅构建主 App，启用 `SIDELOAD_BUILD` 宏，自动剥离 `App Groups` 权限与 Widget 扩展，保证免费 Apple ID 一次安装成功）。
- `project.yml`：**完整上架版**（包含 `SysPulse` 主 App + `SysPulseWidget` 中等尺寸桌面小组件 + App Group 数据互通 + `PrivacyInfo.xcprivacy` 隐私清单）。

```text
├── project.yml                         # 完整上架版 XcodeGen 配置（含 Widget）
├── project-sideload.yml                # 免费自签版 XcodeGen 配置（免 App Group）
├── .github/workflows/ios-build.yml     # GitHub Actions 云端自动编译与打包
├── Shared/                             # 主 App 与小组件共享代码和资源
│   ├── Models/SystemMetrics.swift
│   ├── Persistence/SharedSnapshotStore.swift
│   ├── Telemetry/                      # CPUMonitor / MemoryMonitor / StorageMonitor / DeviceMonitor / ThermalMonitor / NetworkMonitor / SystemTelemetryEngine
│   ├── Utilities/                      # Localization / Formatters / RingBuffer
│   └── Resources/                      # Localizable.xcstrings / DeviceSpecs.json / PrivacyInfo.xcprivacy / Assets.xcassets
├── SysPulse/                           # 主 App 源码、图标与多语言显示名
│   ├── App/
│   └── UI/                             # Navigation / Dashboard / Details / Settings / About（纯原生 List/Form/Gauge/Picker）
├── SysPulseWidget/Sources/             # 中等尺寸桌面小组件
└── SysPulseTests/                      # 核心算法与存储单元测试
```

---

## 无 Mac + 免费 Apple ID 装机教程（Windows 端）

### 第 1 步：推送到 GitHub 自动云端编译 `.ipa`
1. 在 GitHub 上新建一个仓库（公开仓库可无限免费使用 macOS 构建；私有仓库也带有每月免费额度）。
2. 在本目录打开 PowerShell，将代码推送到 GitHub：
   ```powershell
   git init
   git add .
   git commit -m "Initial SysPulse iOS app"
   git branch -M main
   git remote add origin https://github.com/<你的用户名>/<仓库名>.git
   git push -u origin main
   ```
3. 打开 GitHub 仓库的 **Actions** 页面，等待 **iOS Build & Sideload IPA** 工作流运行完成（约 3~5 分钟）。
4. 在工作流运行结果底部的 **Artifacts** 区域，点击下载 **`SysPulse-Sideload-Unsigned-IPA`**，解压得到 `SysPulse-Sideload-Unsigned.ipa`。

### 第 2 步：在 Windows 上用免费 Apple ID 装到 iPhone
1. 在 Windows 上安装 **iTunes**（微软商店外官网版或 Apple Devices）与 **Sideloadly**（[sideloadly.io](https://sideloadly.io/)）或 **AltServer**。
2. 用数据线将 iPhone 连接 Windows 电脑，并在手机上点「信任此电脑」。
3. 打开 **Sideloadly**：
   - 将下载的 `SysPulse-Sideload-Unsigned.ipa` 拖入 IPA 栏；
   - 输入你的**普通免费 Apple ID**；
   - 点击 **Start** 等待自动签名并安装到手机。
4. 首次安装后在 iPhone 上依次开启：
   - **设置 -> 隐私与安全性 -> 开发者模式**（开启后需重启一次手机）；
   - **设置 -> 通用 -> VPN 与设备管理** -> 信任你的 Apple ID 开发者证书。
5. 回到桌面即可打开 **系统脉搏（SysPulse）** 真机体验！（免费签名每 7 天需要续签一次，可在 Sideloadly 中勾选 Wi-Fi 自动续签）。

---

## 未来升级上架 App Store（有 Mac / 云 Mac + \$99 开发者账号）

1. 在 `project.yml` 中修改以下两处为你自己的唯一标识：
   - `PRODUCT_BUNDLE_IDENTIFIER`（例如改为 `com.<你的域名>.syspulse` 和 `com.<你的域名>.syspulse.widget`）
   - `com.apple.security.application-groups` 以及 `Shared/Persistence/SharedSnapshotStore.swift` 中的 `AppGroupConfig.suiteName`（例如改为 `group.com.<你的域名>.syspulse`）
2. 在 macOS 终端运行：
   ```bash
   brew install xcodegen
   xcodegen generate --spec project.yml
   open SysPulse.xcodeproj
   ```
3. 在 Xcode 中选中两个 Target 绑定你的付费开发者 Team，即可 Archive 上传至 TestFlight 并提交 App Store 审核。
