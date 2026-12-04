<div align="center">
  <br>
  <a href="https://github.com/appleoner/PocketPulse-NC03"><img src="./docs/AppIcon.png" alt="PocketPulse App Icon" width="144"></a>
  <br>
  <h1>PocketPulse-NC03</h1>
  <p>A native macOS menu bar telemetry monitor & hidden hardware control center for the <strong>HYBRID Wi-Fi 5G NC03</strong> pocket router (Glisse Liquid Glass UI · Proxy/TUN-bypass ready)</p>
  <p>Built for <strong>macOS 14+</strong> (including macOS 26 / 27 native Liquid Glass) and <strong>NC03_8.00.46</strong> firmware over both USB-C direct ECM and Wi-Fi.</p>
  <p><a href="./README.md">简体中文</a> · <strong>English Documentation</strong> · <a href="https://github.com/appleoner/PocketPulse-NC03/issues">Open an Issue</a> · <a href="https://github.com/appleoner/PocketPulse-NC03/pulls">Submit a PR / MR</a></p>
  <p>
    <a href="https://github.com/appleoner/PocketPulse-NC03"><img alt="Version" src="https://img.shields.io/badge/Version-v1.5.1-0EA5E9?style=flat-square"></a>
    <a href="https://github.com/appleoner/PocketPulse-NC03"><img alt="Platform" src="https://img.shields.io/badge/macOS-14%2B%20(Sonoma%20%2F%20Sequoia%20%2F%2026%2B)-111827?style=flat-square&logo=apple"></a>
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
- **Glisse Liquid Glass UI**: Adaptive 3-density menu bar renderer, focus-loss auto-dismiss popover, click-to-copy masked IPs, searchable raw MGDB probe inspector, and 2x redacted showcase card exporter.

---

## Screenshots

<div align="center">
  <table>
    <tr>
      <td align="center" width="50%">
        <img src="./docs/preview_dashboard.jpg" alt="PocketPulse Dashboard" width="360">
        <br><sub><b>Live Dashboard: Whole-Router Waveform · Monthly Heatmap · Dual-Hop Latency · RF & Hardware Probes</b></sub>
      </td>
      <td align="center" width="50%">
        <img src="./docs/preview_bandlock.jpg" alt="5G Band Lock & Scanner" width="360">
        <br><sub><b>Hardware Control Center: Hidden 5G/4G Band Lock · Optimal Band Scanner · 3-Way Mode</b></sub>
      </td>
    </tr>
  </table>
</div>

---

## Quick Start

### Requirements

- **macOS**: macOS 14.0 Sonoma or newer (macOS 26+ recommended for native Liquid Glass rendering)
- **Toolchain**: Xcode Command Line Tools (`swift` 6.x & `iconutil`)
- **Router**: HYBRID Wi-Fi 5G NC03 (tested on firmware `NC03_8.00.46`)

### Build & Run

```bash
git clone https://github.com/appleoner/PocketPulse-NC03.git
cd PocketPulse-NC03
chmod +x scripts/build_and_run.sh

NC03_PASSWORD='your_router_admin_password' ./scripts/build_and_run.sh
```

> Your admin password is stored locally with `0600` file permissions at `~/Library/Application Support/PocketPulse/.nc03_auth_token`. You can also omit `NC03_PASSWORD` and enter it later via the in-app Settings sheet.

---

## Contributing (Issues & PRs / MRs Welcome!)

**PocketPulse-NC03 is open source under the MIT License — Issues, feature requests, bug reports, and Pull Requests / Merge Requests are warmly welcome!**

- **Open an Issue**: Found a UI glitch, proxy edge case, firmware quirk, or want support for another MeiG / Qualcomm-based 5G MiFi router? Please open an **[Issue](https://github.com/appleoner/PocketPulse-NC03/issues)** with your firmware version and sanitized fields from the built-in **Raw MGDB Inspector**.
- **Submit a Pull Request / Merge Request (PR / MR)**:
  1. Fork this repository and create a feature/fix branch from `main` (e.g. `feat/adapter-xxx` or `fix/ui-xxx`).
  2. Verify the release build locally via `./scripts/build_and_run.sh`.
  3. Open a **[Pull Request](https://github.com/appleoner/PocketPulse-NC03/pulls)** describing what changed and how it was tested — code cleanups, localization, UI polish, and new device adapters are all appreciated!

---

## Disclaimer & License

- This project interacts strictly with your local router's HTTP management endpoints (`192.168.0.1`). Use RF band locking, bridge mode, and cellular redial responsibly on networks you own or administer.
- Licensed under the [MIT License](./LICENSE).
