<div align="center">
  <br>
  <a href="https://github.com/appleoner/PocketPulse-NC03"><img src="./docs/AppIcon.png" alt="PocketPulse App Icon" width="144"></a>
  <br>
  <h1>PocketPulse-NC03</h1>
  <p>面向 <strong>HYBRID Wi-Fi 5G NC03</strong> 随身 Wi-Fi 的原生 macOS 状态栏 &amp; iOS（含 iPhone Duo 折叠适配）监视与硬件控制中心（Glisse Liquid Glass 液态玻璃 · 代理共存）</p>
  <p>原生支持 <strong>macOS 14+</strong>、<strong>iOS 17+ / iOS 27.1+ (iPhone Duo 折叠屏)</strong> 与 <strong>NC03_8.00.46</strong> 固件，支持 USB-C 直连与 Wi-Fi 双接入。</p>
  <p><strong>简体中文</strong> · <a href="./README_EN.md">English Documentation</a> · <a href="https://github.com/appleoner/PocketPulse-NC03/releases/latest">下载 DMG / IPA</a> · <a href="https://github.com/appleoner/PocketPulse-NC03/issues">提交 Issue 反馈</a> · <a href="https://github.com/appleoner/PocketPulse-NC03/pulls">发起 PR / MR 贡献</a></p>
  <p>
    <a href="https://github.com/appleoner/PocketPulse-NC03"><img alt="Version" src="https://img.shields.io/badge/Version-v1.7.0-0EA5E9?style=flat-square"></a>
    <a href="https://github.com/appleoner/PocketPulse-NC03"><img alt="Platform" src="https://img.shields.io/badge/macOS-14%2B%20%7C%20iOS%20%26%20iPhone%20Duo-111827?style=flat-square&logo=apple"></a>
    <a href="https://github.com/appleoner/PocketPulse-NC03"><img alt="Swift" src="https://img.shields.io/badge/Swift-6%20%2F%20SwiftUI-F05138?style=flat-square&logo=swift&logoColor=white"></a>
    <a href="https://github.com/appleoner/PocketPulse-NC03/stargazers"><img alt="GitHub Stars" src="https://img.shields.io/github/stars/appleoner/PocketPulse-NC03?style=flat-square&color=F59E0B&label=Stars"></a>
    <a href="https://github.com/appleoner/PocketPulse-NC03/issues"><img alt="GitHub Issues" src="https://img.shields.io/github/issues/appleoner/PocketPulse-NC03?style=flat-square&color=10B981&label=Issues"></a>
    <a href="./LICENSE"><img alt="License" src="https://img.shields.io/badge/License-MIT-blue?style=flat-square"></a>
  </p>
</div>

---

> [!TIP]
> **Shadowrocket / Clash / Surge 共存说明**：PocketPulse 已在底层请求引擎中直接通过 Darwin BSD Socket + `IP_BOUND_IF` 绑定 `192.168.0.x` 物理/USB 网卡并强制 `Connection: close`，**无需关闭 Shadowrocket / Mihomo / Clash TUN 即可稳定直连 `192.168.0.1` 并消除首次写入 `HTTP 408` 超时**。

> [!NOTE]
> **USB-C 直连稳定建议（macOS 26 / 27）**：如果通过 USB-C 线直连 Mac 使用 `AppleUserECM` 驱动，请使用支持 **USB 3.0（5 Gbps）** 的全功能数据线，部分劣质 USB 2.0 充电线在 macOS 27 下可能出现几十秒后 RX 假死停流的现象。

## 项目简介

**PocketPulse-NC03** 是为 **HYBRID Wi-Fi 5G NC03** 随身 Wi-Fi 打造的原生 Swift / SwiftUI 菜单栏工具。除了把原本需要打开浏览器登录后台才能看到的蜂窝参数搬到菜单栏外，还**解锁了官方网页端刻意屏蔽的隐藏功能**，并对随身 Wi-Fi 的实际使用痛点做了工程化加固：

- **解锁隐藏 5G/4G 锁频段与三档制式**：直接拉起被官方 WebUI 隐藏的 `mnet_band_lock_list`，支持多选 / 单锁 5G NR（`N1 / N28 / N41 / N77 / N78 / N79` 等）与 4G LTE 频段；并绕过界面限制开放 **「仅 5G / 5G·4G 自动 / 仅 4G」** 三档开关，防止信号波动时自动掉回 4G。
- **周边最优频段信号扫描**：按当前 SIM 卡运营商自动筛选候选频段（如移动 `N28 / N41 / N79`），依次临时单锁并等待基带重新驻留，实测平均 `RSRP / SINR` 后按综合得分排序推荐「最优频段」，支持一键锁频与随时中止回滚。
- **顶部频段与 5G 制式胶囊**：顶部直观展示 `5G SA / 5G NSA / 4G`；单锁频段后实时显示当前锁定频段（如 `n41` / `n79`），配合 3GPP TS 38.133 精确换算的 `RSRP / RSRQ / SINR` 与信号格。
- **整机全终端实时网速与防断崖平滑**：结合 Mac 网卡直采与 NC03 底层 `statistics_rx_bytes` / `statistics_tx_bytes`（适配其 ~4.8s 刷新周期并消除 `2.5x` 采样混叠），手机连接热点测速也能实时上屏。
- **跨零点防串日流量账本**：记录 1 天用量、当月总计、本机吞吐、生涯累计上下行占比与月度热力晶格，并针对路由器与 Mac 零点时钟偏差做了跨日防误记与自愈修正。
- **全套硬件监视与应急救援**：
  - 实时监视 **CPU 负载、内存占用、活跃进程数、电池温度、电池电压 (`3.99V`)、容量 (`4700mAh`) 与 CA 载波聚合状态**；
  - 支持 **一键断网重拨（换公网 IP）**、电池寿命保护开关、插电自启、熄屏/休眠策略、Wi-Fi 发射功率调节、IP 透传（桥接模式）、USB 3.0/2.0 模式；
  - 针对开启 ECO 省电导致热点关停失联的问题，提供**免恢复出厂一键强制救回 5GHz Wi-Fi**。
- **Glisse Liquid Glass 界面与中/英双语**：原生菜单栏自适应三档密度（紧凑 / 双行 / 实时折线）、设置页支持**简体中文 / English / 跟随系统**实时切换、失焦自动收起、IP 隐私打码切换与 2x 高清晒图卡片一键导出剪贴板，内置全部 MGDB 探针字段检索器。

---

## 界面预览

### 主看板 & 5G 锁频扫优

<div align="center">
  <table>
    <tr>
      <td align="center" width="50%">
        <img src="./docs/zh_dashboard.png" alt="PocketPulse 主看板" width="340">
        <br><sub><b>主看板：整机实时波形 · 流量热力晶格 · 双跳延迟 · 射频与硬件探针</b></sub>
      </td>
      <td align="center" width="50%">
        <img src="./docs/zh_control_radio.png" alt="5G 锁频与周边寻优" width="420">
        <br><sub><b>硬件控制中心：隐藏 5G/4G 锁频 · 最优频段扫描 · 三档制式</b></sub>
      </td>
    </tr>
  </table>
</div>

### 硬件控制中心 & 配置中心全览

<div align="center">
  <table>
    <tr>
      <td align="center" width="50%">
        <img src="./docs/zh_control_power.png" alt="电源与屏幕控制" width="400">
        <br><sub><b>电源 / 屏幕：电池寿命保护 · 插电自启 · ECO / 休眠 / 熄屏策略</b></sub>
      </td>
      <td align="center" width="50%">
        <img src="./docs/zh_control_link.png" alt="Wi-Fi / USB / 桥接控制" width="400">
        <br><sub><b>Wi-Fi / USB / 桥接：发射功率 · 一键救回 Wi-Fi · USB 3.0 · IP 透传</b></sub>
      </td>
    </tr>
    <tr>
      <td align="center" width="50%">
        <img src="./docs/zh_control_system.png" alt="硬件监视与系统重拨" width="400">
        <br><sub><b>硬件 / 重拨 / 系统：CPU / RAM / 温压 / CA · 一键重拨换 IP · 设备指纹</b></sub>
      </td>
      <td align="center" width="50%">
        <img src="./docs/zh_settings.png" alt="PocketPulse 配置中心" width="380">
        <br><sub><b>配置中心：中/英双语实时切换 · 状态栏三档密度 · 本地 0600 安全凭据</b></sub>
      </td>
    </tr>
  </table>
</div>

### iOS &amp; iPhone Duo 客户端（折叠适配 · 展开双栏控制台）

<div align="center">
  <table>
    <tr>
      <td align="center" width="38%">
        <img src="./docs/ios_compact.png" alt="PocketPulse iOS 单屏版" width="240">
        <br><sub><b>标准 iPhone / Duo 折叠态：底部液态玻璃导航 · 下拉即刻直连刷新</b></sub>
      </td>
      <td align="center" width="62%">
        <img src="./docs/ios_duo_unfolded.png" alt="PocketPulse iPhone Duo 展开双栏版" width="440">
        <br><sub><b>iPhone Duo 展开态 / 宽屏双栏：左看实时波形与探针，右控 5G 锁频 · 支持 <code>UIHingeInteraction</code> 悬停分屏 HUD</b></sub>
      </td>
    </tr>
  </table>
</div>

---

## 快速开始

### macOS 版：直接下载 DMG 安装包（推荐 · 免 Xcode 编译）

> 已提供 **Apple Silicon (M 系列) + Intel 通用双架构（Universal Binary）** `.dmg` 安装包，无需安装 Xcode 即可直接运行：

1. 前往 **[GitHub Releases 页面](https://github.com/appleoner/PocketPulse-NC03/releases/latest)** 下载最新的 `PocketPulse-NC03-v1.7.0.dmg`；
2. 双击打开 `.dmg`，将 **`PocketPulse.app`** 拖入右侧 **`Applications`** 文件夹；
3. 首次打开若遇到 macOS「无法验证开发者 / 已损坏」提示（因为开源版使用本地 Ad-hoc 签名未购买 Apple 开发者公证），在终端执行一行命令放行即可：
   ```bash
   xattr -cr /Applications/PocketPulse.app
   ```
4. 启动后点击底部「**设置**」输入你的 `192.168.0.1` 路由器后台密码即可。

### iOS &amp; iPhone Duo 版：下载 IPA 自签名安装（支持免越狱侧载）

> 已在 **[GitHub Releases 页面](https://github.com/appleoner/PocketPulse-NC03/releases/latest)** 同步发布未签名通用 **`.ipa` 安装包**（`PocketPulse-NC03-iOS-v1.7.0.ipa`，`arm64` 原生构建 · 原生支持 iPhone Duo `UIHingeInteraction` 合盖/半折桌面 HUD/展开双栏三种形态，且同样绕过 Shadowrocket / Stash TUN 直连 `192.168.0.1`）：

- **自签名侧载安装**：下载 `PocketPulse-NC03-iOS-v1.7.0.ipa`，使用 **AltStore / SideStore / Sideloadly / Feather / ESign / TrollStore / 爱思助手** 等任意常用工具用个人 Apple ID 或自签证书直接签名安装；
- **开发者 Xcode 真机构建**：打开 `ios/PocketPulseIOS.xcodeproj`（或用 `xcodegen generate` 生成），选择你的开发团队并连接 iPhone 运行安装，或执行 `./scripts/build_ipa.sh` 重新打包 `.ipa`。

### macOS 源码编译与启动（适合开发者）

- **环境要求**：macOS 14.0 Sonoma 及以上（推荐 macOS 26 / 27 体验完整液态玻璃效果）+ Xcode Command Line Tools（`swift` & `iconutil`）+ HYBRID Wi-Fi 5G NC03（固件 `NC03_8.00.46`）

```bash
git clone https://github.com/appleoner/PocketPulse-NC03.git
cd PocketPulse-NC03
chmod +x scripts/build_and_run.sh scripts/build_dmg.sh

# 传入管理后台密码编译通用二进制、安装 dist/PocketPulse.app 并启动
NC03_PASSWORD='你的路由器后台密码' ./scripts/build_and_run.sh

# （可选）打包 Universal .dmg 安装镜像
./scripts/build_dmg.sh
```

> 密码仅以 `0600` 权限保存在本地 `~/Library/Application Support/PocketPulse/.nc03_auth_token`，不会上传至任何第三方服务；若不通过环境变量传入，也可以在启动后点击底部「设置」再输入保存。

---

## 常见问题（FAQ）

### Q1：Mac 开着 Shadowrocket / Clash / Surge 时，如何做到不关代理也能管理 `192.168.0.1`？
App 内部网络层 [NC03Client.swift](./Sources/PocketPulse/Core/NC03Client.swift) 与 [SystemTelemetry.swift](./Sources/PocketPulse/Core/SystemTelemetry.swift) 使用了 `Darwin.socket` + `IP_BOUND_IF` 自动探测本机 `192.168.0.x` 物理/USB 接口并绕过 `utun*` 虚拟 TUN 网卡直连网关，同时使用 `Connection: close` 避免 NC03 单线程 GoAhead 服务卡住 Keep-Alive 导致 `HTTP 408`。因此你可以**全程开启 Shadowrocket / Clash** 正常使用，无需手动切网或额外写排除规则。

### Q2：为什么在「未锁频（自动）」模式下，顶部不会显示具体是 `n41` 还是 `n79`？
经对 `NC03_8.00.46` 全部 38 个网页 JS 与 179 个底层 MGDB 键全量实测确认：官方固件在**自动未锁频**时固定返回 `mnet_band = ""`、`mnet_band_lock_info = ""`，且高通模组未向 HTTP 层开放当前工作小区 PCI / ARFCN / 频段查询接口。**当你用本工具单锁任意频段（如在频段扫描后点击「锁此频段」）时**，`mnet_band_lock_info` 会立刻生效，顶部胶囊与射频卡片即会实时显示 `n41 / n79` 等当前锁定频段。

### Q3：为什么 USB-C 插上几分钟后突然显示「未连接」，或者 Wi-Fi 突然搜不到？
- 若是 **USB-C 直连突然掉线/收包卡死**：请在终端确认线材协商速率，macOS 27 的 `AppleUserECM` 驱动配合部分劣质 USB 2.0 充电线会出现 RX 停包假死，换用 USB 3.0 5Gbps 数据线或通过 Wi-Fi 连接即可稳定运行。
- 若是 **Wi-Fi 热点消失（重启也搜不到）**：通常是之前启用 `ECO 省电` 导致底层把 `wifi_work_status` 置为 `close` 与 `ap_disable`。插上 USB-C 后进入「硬件控制 → Wi-Fi/USB/桥接 → **强制开启 Wi-Fi**」即可免恢复出厂直接救回热点。

### Q4：支持打开 ADB 或直接修改 NC03 机身屏幕上的 UI 内容吗？
实机 USB 描述符（`ioreg`）确认消费版固件仅枚举标准 CDC-ECM Control/Data 网卡接口，**出厂模式未开放 ADB/串口调试，也未提供修改机身小屏幕排版的 HTTP 接口**（官方仅开放熄屏时间、锁屏密码、ECO 亮屏与底座屏保控制）。PocketPulse 的定位是通过本机状态栏与桌面悬浮面板零风险补齐全部射频、网速与硬件控制能力。

---

## 开源共建 / Contributing

**本项目采用 MIT 协议完全开源，目前由我个人独立开发与维护，非常欢迎大家一起参与优化！** 无论你是 NC03 用户、其他 5G 随身 Wi-Fi 玩家还是 Swift / macOS 开发者，都欢迎通过以下方式参与：

- **提交 Issue**：遇到任何 Bug、界面排版问题、代理兼容异常或有新功能想法（例如适配更多 Meig / 高通随身 Wi-Fi 型号），欢迎随时在 **[Issues 页面](https://github.com/appleoner/PocketPulse-NC03/issues)** 提交反馈（尽量附带固件版本与脱敏后的「底层探针」关键字段，我看到后会优先排查）。
- **发起 Pull Request / Merge Request (PR / MR)**：
  1. `Fork` 本仓库并基于 `main` 创建特性分支（如 `feat/xxx` 或 `fix/xxx`）；
  2. 本地运行 `./scripts/build_and_run.sh` 确认 Swift Release 构建与实机运行正常；
  3. 提交清晰说明改动动机与验证过程的 PR，我会尽快 Review 并合入（Merge）你的代码优化与新机型适配！

---

## 免责声明

- 本项目为基于设备本地 HTTP 管理接口开发的开源监控与控制工具，涉及底层网络制式切换、锁频与电源策略等功能请谨慎操作，切勿在非授权网络环境下滥用。
- 开源许可协议详见 [LICENSE](./LICENSE)（MIT License）。
