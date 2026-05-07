import Foundation

enum ChargerAnalyzer {

    static func analyze(_ state: BatteryState?) -> ChargerReport {
        guard let state else { return unplugged() }

        let adapter = state.adapter
        let charger = state.charger
        let battery = state.battery
        let power   = state.power

        // ── Protocol ──────────────────────────────────────────────────
        let proto = detectProtocol(adapter: adapter)

        // ── Quality Rating ────────────────────────────────────────────
        let quality = rateQuality(adapter: adapter)

        // ── Active PD Profile ─────────────────────────────────────────
        let activePD: BatteryState.PDProfile?
        if let ad = adapter, ad.activePDIndex >= 0 {
            activePD = ad.usbPDProfiles.first { $0.index == ad.activePDIndex }
        } else {
            activePD = nil
        }

        // ── Charging State ────────────────────────────────────────────
        let chState = detectChargingState(charger: charger, adapter: adapter, battery: battery)

        // ── Battery Health ────────────────────────────────────────────
        var healthPct: Double? = nil
        var healthRating: BatteryHealthRating? = nil
        if let b = battery, b.designCapacityMilliampHours > 0 {
            let fcc = Double(b.fccComp1 + b.fccComp2) / 2.0
            healthPct = (fcc / Double(b.designCapacityMilliampHours)) * 100.0
            healthRating = rateHealth(percent: healthPct!, cycles: b.cycleCount)
        }

        // ── Power Telemetry ────────────────────────────────────────────
        var wallPower: Double? = nil
        var sysLoad: Double? = nil
        var efficiency: Double? = nil
        if let p = power, p.systemPowerInMilliwatts > 0 {
            wallPower = Double(p.systemPowerInMilliwatts) / 1000.0
            sysLoad   = Double(p.systemLoadMilliwatts) / 1000.0
            let loss   = Double(p.adapterEfficiencyLossMilliwatts)
            efficiency = ((Double(p.systemPowerInMilliwatts) - loss) / Double(p.systemPowerInMilliwatts)) * 100.0
        }

        return ChargerReport(
            isPluggedIn:           adapter != nil,
            adapterWatts:          adapter?.watts,
            adapterVoltageVolts:   adapter.map { Double($0.voltageMillivolts) / 1000.0 },
            adapterCurrentAmps:    adapter.map { Double($0.currentMilliamps) / 1000.0 },
            isAppleCharger:        (adapter?.adapterID ?? 0) != 0,
            chargingProtocol:      proto,
            quality:               quality,
            activePDProfile:       activePD,
            allPDProfiles:         adapter?.usbPDProfiles ?? [],
            chargingState:         chState,
            chargingCurrentAmps:   charger.map { Double($0.chargingCurrentMilliamps) / 1000.0 },
            chargingVoltageVolts:  charger.map { Double($0.chargingVoltageMillivolts) / 1000.0 },
            thermallyLimitedSeconds: charger?.timeChargingThermallyLimitedSeconds ?? 0,
            stateOfCharge:         battery?.stateOfChargePercent,
            packVoltageVolts:      battery.map { Double($0.packVoltageMillivolts) / 1000.0 },
            batteryHealthPercent:  healthPct,
            batteryHealthRating:   healthRating,
            cycleCount:            battery?.cycleCount,
            cellVoltagesMillivolts: battery?.cellVoltagesMillivolts ?? [],
            wallPowerWatts:        wallPower,
            systemLoadWatts:       sysLoad,
            efficiencyPercent:     efficiency,
            timestamp:             state.timestamp
        )
    }

    // MARK: - Helpers

    private static func unplugged() -> ChargerReport {
        ChargerReport(
            isPluggedIn: false,
            adapterWatts: nil,
            adapterVoltageVolts: nil,
            adapterCurrentAmps: nil,
            isAppleCharger: false,
            chargingProtocol: .unknown,
            quality: .unplugged,
            activePDProfile: nil,
            allPDProfiles: [],
            chargingState: .unplugged,
            chargingCurrentAmps: nil,
            chargingVoltageVolts: nil,
            thermallyLimitedSeconds: 0,
            stateOfCharge: nil,
            packVoltageVolts: nil,
            batteryHealthPercent: nil,
            batteryHealthRating: nil,
            cycleCount: nil,
            cellVoltagesMillivolts: [],
            wallPowerWatts: nil,
            systemLoadWatts: nil,
            efficiencyPercent: nil,
            timestamp: Date()
        )
    }

    private static func detectProtocol(adapter: BatteryState.AdapterInfo?) -> ChargingProtocol {
        guard let ad = adapter else { return .unknown }
        if ad.isWireless { return .wireless }
        if ad.usbPDProfiles.isEmpty {
            return .basicUSB   // No USB-HVC negotiation = basic 5V only
        }
        // Use active profile voltage to name the protocol
        let activeMV = ad.usbPDProfiles.first { $0.index == ad.activePDIndex }?.maxVoltageMillivolts
                       ?? ad.voltageMillivolts
        switch activeMV {
        case ..<6000:  return .usbPD5V
        case 6000..<11000: return .usbPD9V
        case 11000..<17000: return .usbPD15V
        default: return .usbPD20V
        }
    }

    private static func rateQuality(adapter: BatteryState.AdapterInfo?) -> ChargerQuality {
        guard let ad = adapter else { return .unplugged }
        switch ad.watts {
        case ..<20:    return .poor
        case 20..<45:  return .fair
        case 45..<65:  return .good
        case 65..<96:  return .great
        default:       return .excellent
        }
    }

    private static func detectChargingState(
        charger: BatteryState.ChargerInfo?,
        adapter: BatteryState.AdapterInfo?,
        battery: BatteryState.BatteryInfo?
    ) -> ChargingState {
        guard adapter != nil else { return .unplugged }
        guard let ch = charger else { return .notCharging }

        if ch.chargerInhibitReason != 0 { return .inhibited }
        if ch.slowChargingReason != 0   { return .slowCharging }
        if ch.timeChargingThermallyLimitedSeconds > 0 { return .thermalThrottle }

        // notChargingReason == 1 typically means fully charged
        if ch.notChargingReason == 1 { return .fullyCharged }
        if ch.notChargingReason != 0 { return .notCharging }

        if ch.chargingCurrentMilliamps > 100 { return .charging }
        if battery?.stateOfChargePercent == 100 { return .fullyCharged }
        return .notCharging
    }

    private static func rateHealth(percent: Double, cycles: Int) -> BatteryHealthRating {
        // Downgrade based on worst of health% or cycle count
        let byPercent: BatteryHealthRating
        switch percent {
        case 90...:    byPercent = .excellent
        case 80..<90:  byPercent = .good
        case 65..<80:  byPercent = .fair
        default:       byPercent = .replaceSoon
        }

        let byCycles: BatteryHealthRating
        switch cycles {
        case ..<300:    byCycles = .excellent
        case 300..<500: byCycles = .good
        case 500..<800: byCycles = .fair
        default:        byCycles = .replaceSoon
        }

        // Return the worse of the two
        let ratings: [BatteryHealthRating] = [.replaceSoon, .fair, .good, .excellent]
        let pIdx = ratings.firstIndex(of: byPercent) ?? 0
        let cIdx = ratings.firstIndex(of: byCycles) ?? 0
        return ratings[min(pIdx, cIdx)]
    }
}
