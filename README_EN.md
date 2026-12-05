<div align="center">
  <br>
  <a href="https://github.com/appleoner/PocketPulse-NC03"><img src="./docs/AppIcon.png" alt="PocketPulse App Icon" width="144"></a>
  <br>
  <h1>PocketPulse-NC03</h1>
  <p>A native macOS menu bar &amp; iOS / iPhone Duo telemetry monitor and hidden hardware control center for the <strong>HYBRID Wi-Fi 5G NC03</strong> pocket router (Glisse Liquid Glass UI · Proxy/TUN-bypass ready)</p>
  <p>Built for <strong>macOS 14+</strong>, <strong>iOS 17+ / iOS 27.1+ (iPhone Duo foldable)</strong>, and <strong>NC03_8.00.46</strong> firmware over both USB-C direct ECM and Wi-Fi.</p>
  <p><a href="./README.md">简体中文</a> · <strong>English Documentation</strong> · <a href="https://github.com/appleoner/PocketPulse-NC03/releases/latest">Download DMG / IPA</a> · <a href="https://github.com/appleoner/PocketPulse-NC03/issues">Open an Issue</a> · <a href="https://github.com/appleoner/PocketPulse-NC03/pulls">Submit a PR / MR</a></p>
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
> **Coexists with Shadowrocket / Clash / Surge**: PocketPulse implements a low-level Darwin BSD Socket HTTP/1.1 transport bound via `IP_BOUND_IF` to your `192.168.0.x` physical/USB interface with `Connection: close`. **You never need to turn off your VPN / TUN proxy** to manage `192.168.0.1`, and single-threaded GoAhead `HTTP 408` stalls are eliminated.

> [!NOTE]
> **USB-C Stability on macOS 26 / 27**: When connecting over USB-C (`AppleUserECM`), use a **USB 3.0 (5 Gbps)** data cable. Some USB 2.0 charging-only/low-quality cables suffer RX stalls after ~1–20s under macOS 27 DriverKit `AppleUserECM`.

## Overview

**PocketPulse-NC03** brings deep cellular diagnostics, whole-router throughput telemetry, and hidden hardware controls for the **HYBRID Wi-Fi 5G NC03** directly to your macOS menu bar in pure Swift 6 / SwiftUI:

- **Unlock Hidden 5G/4G Band Locking & 3-Way Network Mode**: Unlocks the `mnet_band_lock_list` hidden by the stock WebUI (`N1 / N28 / N41 / N77 / N78 / N79` + LTE bands) and exposes the hidden **`5G Only` / `Auto (5G/4G)` / `4G Only`** preference switch so your router stops dropping back to LTE unnecessarily.
- **Active Optimal Band Scanner**: Automatically picks candidate bands for your SIM carrier (e.g., `N28 / N41 / N79`), temporarily locks and probes settled 3GPP `RSRP` & `SINR` metrics for each band, ranks the strongest band with one-click lock, and always restores your prior lock on completion or cancellation.
- **Whole-Router Live Speed & Rollover-Safe Ledger**: Tracks both your Mac NIC counters and the router's device-wide `statistics_rx_bytes` / `statistics_tx_bytes` counters (compensated for NC03's ~4.8s flush cadence to eliminate `2.5x` aliasing spikes), so speed tests run on Wi-Fi-connected phones also appear on your Mac dashboard. Includes midnight clock-skew protection and a 31-day usage heatmap.
- **Hardware Sensors & Safe Wi-Fi Recovery**: Live monitoring for CPU load, RAM usage, process count, battery temperature, battery voltage, capacity, Carrier Aggregation (`CA`), TX power, USB 3.0/2.0 tethering, IP passthrough (bridge mode), one-click cellular redial, and multi-step **5GHz Wi-Fi AP recovery** (if ECO mode ever shuts off Wi-Fi broadcast).
- **Glisse Liquid Glass UI & Bilingual Support**: Adaptive 3-density menu bar renderer, live **English / 简体中文 / System** language switch in Settings, focus-loss auto-dismiss popover, click-to-copy masked IPs, searchable raw MGDB probe inspector, and 2x redacted showcase card exporter.

---

## Screenshots

### Dashboard & Hidden 5G Band Lock / Scanner

<div align="center">
  <table>
    <tr>
      <td align="center" width="50%">
        <img src="./docs/en_dashboard.png" alt="PocketPulse Dashboard (English)" width="340">
        <br><sub><b>Live Dashboard: Whole-Router Waveform · Monthly Heatmap · Dual-Hop Ping · RF & CPU/Battery</b></sub>
      </td>
      <td align="center" width="50%">
        <img src="./docs/en_control_radio.png" alt="5G Band Lock & Scanner (English)" width="420">
        <br><sub><b>Hardware Control Center: Hidden 5G/4G Band Lock · Optimal Band Scanner · 3-Way RAT Mode</b></sub>
      </td>
    </tr>
  </table>
</div>

### Hardware Control Center & Settings Overview

<div align="center">
  <table>
    <tr>
      <td align="center" width="50%">
        <img src="./docs/en_control_power.png" alt="Power & Screen Controls (English)" width="400">
        <br><sub><b>Power & Screen: Battery Safe-Charge · Auto Power-On · ECO / Idle Sleep / LCD Timeout</b></sub>
      </td>
      <td align="center" width="50%">
        <img src="./docs/en_control_link.png" alt="Wi-Fi, USB & Bridge Controls (English)" width="400">
        <br><sub><b>Wi-Fi / USB / Bridge: TX Power · One-Click Wi-Fi Rescue · USB 3.0 · IP Passthrough</b></sub>
      </td>
    </tr>
    <tr>
      <td align="center" width="50%">
        <img src="./docs/en_control_system.png" alt="Hardware Telemetry & Redial (English)" width="400">
        <br><sub><b>System & Redial: CPU / RAM / Temp / Voltage / CA · 1-Click IP Redial · Device Fingerprint</b></sub>
      </td>
      <td align="center" width="50%">
        <img src="./docs/en_settings.png" alt="PocketPulse Settings (English)" width="380">
        <br><sub><b>Settings: Live English / Chinese Switch · Menu Bar Density · Local 0600 Credential Storage</b></sub>
      </td>
    </tr>
  </table>
</div>

### iOS &amp; iPhone Duo App (Hinge-Aware Dual-Pane Command Center)

<div align="center">
  <table>
    <tr>
      <td align="center" width="38%">
        <img src="./docs/ios_compact.png" alt="PocketPulse iOS Compact" width="240">
        <br><sub><b>Standard iPhone / Duo Cover: Liquid Glass Tab Bar · Pull-to-Refresh</b></sub>
      </td>
      <td align="center" width="62%">
        <img src="./docs/ios_duo_unfolded_en.png" alt="PocketPulse iPhone Duo Unfolded" width="440">
        <br><sub><b>iPhone Duo Unfolded / Wide Screen: Side-by-side Live Telemetry &amp; 5G Controls · Flex Stand HUD via <code>UIHingeInteraction</code></b></sub>
      </td>
    </tr>
  </table>
</div>

---

## Quick Start

### macOS: Pre-Built DMG Download (Recommended · No Xcode Required)

> Universal Binary (**Apple Silicon + Intel**) `.dmg` releases are published directly on GitHub — zero local compilation required:

1. Download **`PocketPulse-NC03-v1.7.0.dmg`** from **[GitHub Releases](https://github.com/appleoner/PocketPulse-NC03/releases/latest)**.
2. Open the `.dmg` and drag **`PocketPulse.app`** into **`Applications`**.
3. Because this open-source build uses ad-hoc signing without paid Apple notarization, if macOS Gatekeeper warns on first launch, run this one-liner in Terminal:
   ```bash
   xattr -cr /Applications/PocketPulse.app
   ```
4. Open PocketPulse, click **Settings**, and enter your `192.168.0.1` router password.

### iOS &amp; iPhone Duo: Sideload / Self-Sign IPA

> Unsigned `arm64` `.ipa` packages (**`PocketPulse-NC03-iOS-v1.7.0.ipa`**) are published alongside the macOS DMG in **[GitHub Releases](https://github.com/appleoner/PocketPulse-NC03/releases/latest)** — including native **`UIHingeInteraction`** posture adaptation for **iPhone Duo** (Cover TabView / Half-Open Flex Desk HUD / Unfolded Dual-Pane Command Center) and Darwin `IP_BOUND_IF` VPN/TUN bypass:

- **Sideload &amp; Self-Sign**: Download `PocketPulse-NC03-iOS-v1.7.0.ipa` and sign/install it with **AltStore, SideStore, Sideloadly, Feather, ESign, or TrollStore**.
- **Build from Source in Xcode**: Open `ios/PocketPulseIOS.xcodeproj`, select your signing team, and run directly on your iPhone, or run `./scripts/build_ipa.sh` to generate a fresh unsigned `.ipa`.

### macOS: Build from Source (For Developers)

- **Requirements**: macOS 14.0 Sonoma or newer (macOS 26+ recommended for native Liquid Glass) · Xcode Command Line Tools (`swift` & `iconutil`) · HYBRID Wi-Fi 5G NC03 (`NC03_8.00.46`)

```bash
git clone https://github.com/appleoner/PocketPulse-NC03.git
cd PocketPulse-NC03
chmod +x scripts/build_and_run.sh scripts/build_dmg.sh

NC03_PASSWORD='your_router_admin_password' ./scripts/build_and_run.sh

# Optional: build a Universal .dmg installer in dist/
./scripts/build_dmg.sh
```

> Your admin password is stored locally with `0600` file permissions at `~/Library/Application Support/PocketPulse/.nc03_auth_token`. You can also omit `NC03_PASSWORD` and enter it later via the in-app Settings sheet.

---

## Contributing (Issues & PRs / MRs Welcome!)

**PocketPulse-NC03 is open source under the MIT License. I currently develop and maintain this project solo — Issues, feature ideas, bug reports, and Pull Requests / Merge Requests are always welcome!**

- **Open an Issue**: Found a UI glitch, proxy edge case, firmware quirk, or want support for another MeiG / Qualcomm-based 5G MiFi router? Please open an **[Issue](https://github.com/appleoner/PocketPulse-NC03/issues)** with your firmware version and sanitized fields from the built-in **Raw MGDB Inspector**.
- **Submit a Pull Request / Merge Request (PR / MR)**:
  1. Fork this repository and create a feature/fix branch from `main` (e.g. `feat/adapter-xxx` or `fix/ui-xxx`).
  2. Verify the release build locally via `./scripts/build_and_run.sh`.
  3. Open a **[Pull Request](https://github.com/appleoner/PocketPulse-NC03/pulls)** describing what changed and how it was tested — I review incoming PRs personally and gladly merge code improvements, localization refinements, UI polish, and new device adapters!

---

## Disclaimer & License

- This project interacts strictly with your local router's HTTP management endpoints (`192.168.0.1`). Use RF band locking, bridge mode, and cellular redial responsibly on networks you own or administer.
- Licensed under the [MIT License](./LICENSE).
