import Foundation
import Combine
import IOKit

final class BatteryMonitor: ObservableObject {
    @Published var batteryState: BatteryState?

    private var timer: Timer?
    private let interval: TimeInterval = 5.0

    func start() {
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            self?.refresh()
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func refresh() {
        DispatchQueue.global(qos: .utility).async {
            let state = Self.readFromIOKit()
            DispatchQueue.main.async {
                self.batteryState = state
            }
        }
    }

    // MARK: - IOKit Read

    private static func readFromIOKit() -> BatteryState? {
        let service = IOServiceGetMatchingService(
            kIOMainPortDefault,
            IOServiceMatching("AppleSmartBattery")
        )
        guard service != IO_OBJECT_NULL else { return nil }
        defer { IOObjectRelease(service) }

        var props: Unmanaged<CFMutableDictionary>?
        guard IORegistryEntryCreateCFProperties(service, &props, kCFAllocatorDefault, 0) == KERN_SUCCESS,
              let dict = props?.takeRetainedValue() as? [String: Any] else {
            return nil
        }

        return parse(dict: dict)
    }

    // MARK: - Parsing

    private static func parse(dict: [String: Any]) -> BatteryState {
        let adapter  = parseAdapter(dict: dict)
        let charger  = parseCharger(dict: dict)
        let battery  = parseBattery(dict: dict)
        let power    = parsePower(dict: dict)

        return BatteryState(
            adapter: adapter,
            charger: charger,
            battery: battery,
            power: power,
            timestamp: Date()
        )
    }

    // MARK: Adapter

    private static func parseAdapter(dict: [String: Any]) -> BatteryState.AdapterInfo? {
        // AppleRawAdapterDetails is an array; AdapterDetails is the dict.
        // Prefer AdapterDetails as the primary source.
        guard let adRaw = dict["AdapterDetails"] as? [String: Any],
              let watts = adRaw["Watts"] as? Int, watts > 0 else {
            return nil
        }

        let pdProfiles = parsePDProfiles(adRaw: adRaw)
        let activePDIndex = adRaw["UsbHvcHvcIndex"] as? Int ?? -1

        return BatteryState.AdapterInfo(
            isWireless: adRaw["IsWireless"] as? Bool ?? false,
            adapterID: adRaw["AdapterID"] as? Int ?? 0,
            voltageMillivolts: adRaw["AdapterVoltage"] as? Int ?? 0,
            currentMilliamps: adRaw["Current"] as? Int ?? 0,
            watts: watts,
            familyCode: (adRaw["FamilyCode"] as? NSNumber)?.uint64Value ?? 0,
            usbPDProfiles: pdProfiles,
            activePDIndex: activePDIndex
        )
    }

    private static func parsePDProfiles(adRaw: [String: Any]) -> [BatteryState.PDProfile] {
        guard let menu = adRaw["UsbHvcMenu"] as? [[String: Any]] else { return [] }
        return menu.compactMap { entry in
            guard let index   = entry["Index"] as? Int,
                  let maxCur  = entry["MaxCurrent"] as? Int,
                  let maxVolt = entry["MaxVoltage"] as? Int else { return nil }
            return BatteryState.PDProfile(
                index: index,
                maxCurrentMilliamps: maxCur,
                maxVoltageMillivolts: maxVolt
            )
        }
    }

    // MARK: Charger

    private static func parseCharger(dict: [String: Any]) -> BatteryState.ChargerInfo? {
        guard let chRaw = dict["ChargerData"] as? [String: Any] else { return nil }
        return BatteryState.ChargerInfo(
            chargingVoltageMillivolts: chRaw["ChargingVoltage"] as? Int ?? 0,
            chargingCurrentMilliamps: chRaw["ChargingCurrent"] as? Int ?? 0,
            notChargingReason: chRaw["NotChargingReason"] as? Int ?? 0,
            slowChargingReason: chRaw["SlowChargingReason"] as? Int ?? 0,
            chargerInhibitReason: chRaw["ChargerInhibitReason"] as? Int ?? 0,
            timeChargingThermallyLimitedSeconds: chRaw["TimeChargingThermallyLimited"] as? Int ?? 0,
            chargerID: chRaw["ChargerID"] as? Int ?? 0
        )
    }

    // MARK: Battery

    private static func parseBattery(dict: [String: Any]) -> BatteryState.BatteryInfo? {
        let soc = dict["CurrentCapacity"] as? Int ?? 0
        let packVolt = dict["AppleRawBatteryVoltage"] as? Int ?? 0

        guard let bdRaw = dict["BatteryData"] as? [String: Any] else {
            return BatteryState.BatteryInfo(
                stateOfChargePercent: soc,
                packVoltageMillivolts: packVolt,
                cycleCount: dict["CycleCount"] as? Int ?? 0,
                designCapacityMilliampHours: 0,
                fccComp1: 0,
                fccComp2: 0,
                cellVoltagesMillivolts: []
            )
        }

        // Cell voltages arrive as NSArray of NSNumber
        var cellVolts: [Int] = []
        if let raw = bdRaw["CellVoltage"] as? [Int] {
            cellVolts = raw
        } else if let raw = bdRaw["CellVoltage"] as? [NSNumber] {
            cellVolts = raw.map { $0.intValue }
        }

        return BatteryState.BatteryInfo(
            stateOfChargePercent: soc,
            packVoltageMillivolts: packVolt,
            cycleCount: bdRaw["CycleCount"] as? Int ?? (dict["CycleCount"] as? Int ?? 0),
            designCapacityMilliampHours: bdRaw["DesignCapacity"] as? Int ?? 0,
            fccComp1: bdRaw["FccComp1"] as? Int ?? 0,
            fccComp2: bdRaw["FccComp2"] as? Int ?? 0,
            cellVoltagesMillivolts: cellVolts
        )
    }

    // MARK: Power Telemetry

    private static func parsePower(dict: [String: Any]) -> BatteryState.PowerTelemetry? {
        guard let ptRaw = dict["PowerTelemetryData"] as? [String: Any] else { return nil }
        let sysVolt = ptRaw["SystemVoltageIn"] as? Int ?? 0
        let sysCur  = ptRaw["SystemCurrentIn"] as? Int ?? 0
        guard sysVolt > 0 else { return nil }
        return BatteryState.PowerTelemetry(
            systemVoltageInMillivolts: sysVolt,
            systemCurrentInMilliamps: sysCur,
            systemPowerInMilliwatts: ptRaw["SystemPowerIn"] as? Int ?? 0,
            systemLoadMilliwatts: ptRaw["SystemLoad"] as? Int ?? 0,
            adapterEfficiencyLossMilliwatts: ptRaw["AdapterEfficiencyLoss"] as? Int ?? 0
        )
    }
}
