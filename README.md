# ChargeWatch

A lightweight macOS menu bar app that gives you real-time insight into your MacBook's charging quality, USB Power Delivery negotiation, battery health, and power flow — all read directly from the system without any subprocess or third-party dependency.

![macOS 13+](https://img.shields.io/badge/macOS-13%2B-blue)
![Swift 5](https://img.shields.io/badge/Swift-5-orange)
![License MIT](https://img.shields.io/badge/license-MIT-green)

---

## What it does

Most people plug in a USB-C charger and assume it's working correctly. ChargeWatch tells you exactly what's happening:

- **Which USB-PD profile your charger negotiated** — 5 V, 9 V, 15 V, or 20 V, and what profiles it advertised
- **Whether your charger is powerful enough** for your workload, or if the battery is silently supplementing
- **Why charging may have stopped** — fully charged, thermally throttled, inhibited, or slow-charge mode
- **Your battery's real health** — calculated from the gauge chip's learned full-charge capacity vs. design capacity, not just Apple's rounded figure
- **Per-cell voltages and balance** — flags imbalanced cells before they become a problem
- **Adapter efficiency** — how much power is lost between the wall and your system

---

## Screenshots

| Plugged in — USB-PD 20 V | Unplugged |
|---|---|
| ⚡ 65W · Great · USB-PD 20V | ⚡ · Unplugged |

The menu bar icon is color-coded by charger quality:

| Color | Meaning |
|---|---|
| 🟢 Green | Great (65–95 W) or Excellent (96 W+) |
| 🟡 Yellow | Good (45–64 W) |
| 🟠 Orange | Fair (20–44 W) — may drain under load |
| 🔴 Red | Poor (< 20 W) — will drain under any real workload |
| ⚫ Gray | Unplugged |

---

## Data source

ChargeWatch reads the `AppleSmartBattery` IOService directly via **IOKit** — the same source that Apple's own battery menu and coconutBattery use. No shell commands are spawned; the IOKit read is synchronous and very cheap. Data refreshes every **5 seconds**.

### Fields read and what they mean

| IOKit Key | Used for |
|---|---|
| `AdapterDetails.Watts` | Charger wattage |
| `AdapterDetails.AdapterVoltage` | Negotiated adapter voltage (mV) |
| `AdapterDetails.Current` | Negotiated adapter current (mA) |
| `AdapterDetails.UsbHvcMenu` | Full USB-PD profile negotiation table |
| `AdapterDetails.UsbHvcHvcIndex` | Which PD profile is currently active |
| `AdapterDetails.AdapterID` | 0 = third-party, non-zero = Apple charger |
| `ChargerData.ChargingCurrent` | Actual current flowing into the battery (mA) |
| `ChargerData.ChargingVoltage` | Target per-cell charge voltage (mV) |
| `ChargerData.NotChargingReason` | Why the charger stopped charging |
| `ChargerData.SlowChargingReason` | Why charging is throttled |
| `ChargerData.ChargerInhibitReason` | Why the charger is inhibited |
| `ChargerData.TimeChargingThermallyLimited` | Seconds spent thermally throttled |
| `BatteryData.CellVoltage` | Per-cell voltages (mV) |
| `BatteryData.FccComp1` / `FccComp2` | Learned full-charge capacity (mAh) |
| `BatteryData.DesignCapacity` | Original design capacity (mAh) |
| `BatteryData.CycleCount` | Charge cycle count |
| `PowerTelemetryData.SystemPowerIn` | Total wall power drawn (mW) |
| `PowerTelemetryData.SystemLoad` | Total system power consumption (mW) |
| `PowerTelemetryData.AdapterEfficiencyLoss` | Conversion losses in the adapter (mW) |

---

## Analysis logic

### Charging protocol
Determined by the presence and content of `UsbHvcMenu`:
- **No menu** → Basic USB 5 V (no Power Delivery negotiation)
- **Menu present, active index 0** → USB-PD 5 V (~15 W)
- **Active index 1** → USB-PD 9 V (~27 W)
- **Active index 2** → USB-PD 15 V (~45 W)
- **Active index 3** → USB-PD 20 V (~65 W)

### Charger quality rating
| Wattage | Rating |
|---|---|
| < 20 W | Poor — drains under any real load |
| 20–44 W | Fair — may drain under moderate load |
| 45–64 W | Good — sufficient for most tasks |
| 65–95 W | Great — covers most MacBook Pro models |
| ≥ 96 W | Excellent — full-speed charging for M-series Pro/Max |

### Battery health
```
Health % = average(FccComp1, FccComp2) / DesignCapacity × 100
```
Rated as:
- **Excellent** ≥ 90% and < 300 cycles
- **Good** ≥ 80% and < 500 cycles
- **Fair** ≥ 65% and < 800 cycles
- **Replace Soon** — below thresholds

### Cell balance
Cells are considered imbalanced if the spread between the highest and lowest cell voltage exceeds **50 mV**. A warning is shown in the popover.

### Adapter underpowered
If `SystemLoad > SystemPowerIn + 2W`, the adapter cannot sustain the current workload and the battery is supplementing — a warning is surfaced.

### Efficiency
```
Efficiency % = (SystemPowerIn − AdapterEfficiencyLoss) / SystemPowerIn × 100
```
Below 85% triggers a warning.

---

## Requirements

- macOS 13 Ventura or later
- Apple Silicon or Intel Mac with a built-in battery

---

## Installation

### Download
Grab the latest `ChargeWatch-vX.X.X.dmg` from the [Releases](https://github.com/adyscorpius/ChargeWatch/releases) page, open it, and drag `ChargeWatch.app` to your Applications folder.

> **First launch:** Because the app is unsigned, macOS Gatekeeper will block it. Right-click `ChargeWatch.app` → **Open** → **Open** to grant a one-time exception.

### Build from source
```bash
git clone https://github.com/adyscorpius/ChargeWatch.git
cd ChargeWatch
open ChargeWatch.xcodeproj
```
Select the **ChargeWatch** scheme, set your team in Signing & Capabilities, and hit **Run** (⌘R).

---

## Project structure

```
ChargeWatch/
├── ChargeWatchApp.swift        # @main entry, NSApplicationDelegateAdaptor
├── AppDelegate.swift           # NSStatusItem + NSPopover lifecycle
├── Info.plist                  # LSUIElement=YES (no Dock icon)
├── Models/
│   ├── BatteryState.swift      # Parsed IOKit data structs
│   └── ChargerReport.swift     # Analysis output model + enums
├── Services/
│   ├── BatteryMonitor.swift    # IOKit reader, Timer-based refresh, @Published
│   └── ChargerAnalyzer.swift   # Pure functions: BatteryState → ChargerReport
└── Views/
    ├── MenuBarView.swift        # Root SwiftUI popover (header + footer)
    └── SectionViews.swift       # Charger / Charging State / Battery / Power Flow sections
```

---

## Releasing

Releases are built automatically by GitHub Actions on version tags:

```bash
git tag v1.0.0
git push origin v1.0.0
```

The workflow (`.github/workflows/release.yml`) will:
1. Build the `Release` configuration with `xcodebuild`
2. Package the `.app` into a `.dmg` using `hdiutil`
3. Publish a GitHub Release with auto-generated notes and the DMG attached

---

## Privacy

ChargeWatch reads only local hardware telemetry via IOKit. It makes no network requests, collects no data, and has no analytics.

---

## License

MIT — see [LICENSE](LICENSE) for details.
