import Foundation

/// All parsed telemetry from the AppleSmartBattery IOService.
struct BatteryState {
    // MARK: - Adapter
    struct AdapterInfo {
        let isWireless: Bool
        let adapterID: Int          // 0 = third-party, non-zero = Apple
        let voltageMillivolts: Int  // e.g. 20000 mV = 20 V
        let currentMilliamps: Int   // e.g. 3250 mA
        let watts: Int              // e.g. 65 W
        let familyCode: UInt64
        let usbPDProfiles: [PDProfile]   // USB-HVC negotiation table
        let activePDIndex: Int           // UsbHvcHvcIndex
    }

    struct PDProfile {
        let index: Int
        let maxCurrentMilliamps: Int
        let maxVoltageMillivolts: Int

        var maxWatts: Double {
            Double(maxCurrentMilliamps) * Double(maxVoltageMillivolts) / 1_000_000.0
        }

        var voltageVolts: Double { Double(maxVoltageMillivolts) / 1000.0 }
    }

    // MARK: - Charger
    struct ChargerInfo {
        let chargingVoltageMillivolts: Int   // Target per-cell voltage
        let chargingCurrentMilliamps: Int    // Actual current to battery
        let notChargingReason: Int
        let slowChargingReason: Int
        let chargerInhibitReason: Int
        let timeChargingThermallyLimitedSeconds: Int
        let chargerID: Int
    }

    // MARK: - Battery
    struct BatteryInfo {
        let stateOfChargePercent: Int        // 0–100
        let packVoltageMillivolts: Int
        let cycleCount: Int
        let designCapacityMilliampHours: Int
        let fccComp1: Int                    // Learned full-charge capacity (mAh)
        let fccComp2: Int
        let cellVoltagesMillivolts: [Int]    // Per-cell voltages
    }

    // MARK: - Power Telemetry
    struct PowerTelemetry {
        let systemVoltageInMillivolts: Int   // Wall voltage at input
        let systemCurrentInMilliamps: Int
        let systemPowerInMilliwatts: Int     // Total wall power drawn
        let systemLoadMilliwatts: Int        // Total system consumption
        let adapterEfficiencyLossMilliwatts: Int
    }

    // MARK: - Root
    let adapter: AdapterInfo?
    let charger: ChargerInfo?
    let battery: BatteryInfo?
    let power: PowerTelemetry?
    let timestamp: Date

    var isPluggedIn: Bool { adapter != nil }
}
