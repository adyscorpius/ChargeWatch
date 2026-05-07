import SwiftUI

// MARK: - Quality Rating

enum ChargerQuality: String, CaseIterable {
    case poor      = "Poor"
    case fair      = "Fair"
    case good      = "Good"
    case great     = "Great"
    case excellent = "Excellent"
    case unplugged = "Unplugged"

    var color: QualityColor {
        switch self {
        case .poor:      return .red
        case .fair:      return .orange
        case .good:      return .yellow
        case .great:     return .green
        case .excellent: return .green
        case .unplugged: return .gray
        }
    }

    var icon: String {
        switch self {
        case .poor:      return "exclamationmark.triangle.fill"
        case .fair:      return "minus.circle.fill"
        case .good:      return "checkmark.circle"
        case .great:     return "checkmark.circle.fill"
        case .excellent: return "bolt.circle.fill"
        case .unplugged: return "bolt.slash.fill"
        }
    }
}

enum QualityColor {
    case red, orange, yellow, green, gray

    var color: Color {
        switch self {
        case .red:    return .red
        case .orange: return Color.orange
        case .yellow: return Color.yellow
        case .green:  return .green
        case .gray:   return .secondary
        }
    }

    var nsColor: NSColor {
        switch self {
        case .red:    return .systemRed
        case .orange: return .systemOrange
        case .yellow: return .systemYellow
        case .green:  return .systemGreen
        case .gray:   return .secondaryLabelColor
        }
    }
}

// MARK: - Charging Protocol

enum ChargingProtocol: String {
    case basicUSB    = "Basic USB 5V"
    case usbPD5V     = "USB-PD 5V"
    case usbPD9V     = "USB-PD 9V"
    case usbPD15V    = "USB-PD 15V"
    case usbPD20V    = "USB-PD 20V"
    case magsafe     = "MagSafe"
    case wireless    = "Wireless"
    case unknown     = "Unknown"

    var isHighPower: Bool {
        switch self {
        case .usbPD15V, .usbPD20V, .magsafe: return true
        default: return false
        }
    }
}

// MARK: - Charging State

enum ChargingState: String {
    case charging        = "Charging"
    case notCharging     = "Not Charging"
    case fullyCharged    = "Fully Charged"
    case inhibited       = "Inhibited"
    case slowCharging    = "Slow Charging"
    case thermalThrottle = "Thermally Limited"
    case unplugged       = "Unplugged"
}

// MARK: - Battery Health

enum BatteryHealthRating: String {
    case excellent  = "Excellent"
    case good       = "Good"
    case fair       = "Fair"
    case replaceSoon = "Replace Soon"

    var color: Color {
        switch self {
        case .excellent:   return .green
        case .good:        return .green
        case .fair:        return .orange
        case .replaceSoon: return .red
        }
    }
}

// MARK: - Report

struct ChargerReport {
    // Adapter
    let isPluggedIn: Bool
    let adapterWatts: Int?
    let adapterVoltageVolts: Double?
    let adapterCurrentAmps: Double?
    let isAppleCharger: Bool
    let chargingProtocol: ChargingProtocol
    let quality: ChargerQuality
    var qualityColor: QualityColor { quality.color }
    let activePDProfile: BatteryState.PDProfile?
    let allPDProfiles: [BatteryState.PDProfile]

    // Charging state
    let chargingState: ChargingState
    let chargingCurrentAmps: Double?       // Actual current flowing into battery
    let chargingVoltageVolts: Double?      // Target cell voltage
    let thermallyLimitedSeconds: Int

    // Battery
    let stateOfCharge: Int?
    let packVoltageVolts: Double?
    let batteryHealthPercent: Double?
    let batteryHealthRating: BatteryHealthRating?
    let cycleCount: Int?
    let cellVoltagesMillivolts: [Int]
    var cellVoltageSpreadMillivolts: Int? {
        guard cellVoltagesMillivolts.count > 1,
              let mn = cellVoltagesMillivolts.min(),
              let mx = cellVoltagesMillivolts.max() else { return nil }
        return mx - mn
    }
    var cellBalanceWarning: Bool { (cellVoltageSpreadMillivolts ?? 0) > 50 }

    // Power flow
    let wallPowerWatts: Double?
    let systemLoadWatts: Double?
    let efficiencyPercent: Double?
    var isAdapterUnderpowered: Bool {
        guard let load = systemLoadWatts, let wall = wallPowerWatts else { return false }
        return load > wall + 2  // 2W tolerance
    }
    var efficiencyWarning: Bool { (efficiencyPercent ?? 100) < 85 }

    // Warnings
    var warnings: [String] {
        var w: [String] = []
        if cellBalanceWarning { w.append("Cell voltage imbalance detected") }
        if efficiencyWarning  { w.append("Low adapter efficiency (<85%)") }
        if isAdapterUnderpowered { w.append("Adapter underpowered for current load") }
        if thermallyLimitedSeconds > 0 {
            w.append("Charging thermally throttled")
        }
        return w
    }

    // Timestamp
    let timestamp: Date
}
