import SwiftUI

// MARK: - Reusable Section Container

struct SectionView<Content: View>: View {
    let title: String
    let systemImage: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: systemImage)
                .font(.caption.weight(.semibold))
                .foregroundColor(.secondary)
                .padding(.bottom, 2)

            content()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

// MARK: - Info Row

struct InfoRow: View {
    let label: String
    let value: String
    var valueColor: Color = .primary
    var bold: Bool = false

    var body: some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundColor(.secondary)
            Spacer()
            Text(value)
                .font(bold ? .subheadline.bold() : .subheadline)
                .foregroundColor(valueColor)
        }
    }
}

// MARK: - Charger Section

struct ChargerSectionContent: View {
    let report: ChargerReport

    var body: some View {
        VStack(spacing: 6) {
            // Quality badge
            HStack {
                Image(systemName: report.quality.icon)
                    .foregroundColor(report.qualityColor.color)
                Text(report.quality.rawValue)
                    .font(.subheadline.bold())
                    .foregroundColor(report.qualityColor.color)
                Spacer()
                if !report.isAppleCharger && report.isPluggedIn {
                    Text("Third-party")
                        .font(.caption)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.orange.opacity(0.15))
                        .foregroundColor(.orange)
                        .clipShape(Capsule())
                }
            }

            if let watts = report.adapterWatts {
                InfoRow(label: "Wattage", value: "\(watts) W", bold: true)
            }
            if let v = report.adapterVoltageVolts {
                InfoRow(label: "Adapter Voltage", value: String(format: "%.1f V", v))
            }
            if let a = report.adapterCurrentAmps {
                InfoRow(label: "Adapter Current", value: String(format: "%.2f A", a))
            }
            InfoRow(label: "Protocol", value: report.chargingProtocol.rawValue)

            // USB-PD profiles table
            if !report.allPDProfiles.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("USB-PD Profiles")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .padding(.top, 4)

                    ForEach(report.allPDProfiles, id: \.index) { profile in
                        HStack {
                            if profile.index == report.activePDProfile?.index {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.caption2)
                                    .foregroundColor(.green)
                            } else {
                                Image(systemName: "circle")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                            Text(String(format: "%.0fV / %.1fA  (%.0fW)",
                                        profile.voltageVolts,
                                        Double(profile.maxCurrentMilliamps) / 1000.0,
                                        profile.maxWatts))
                                .font(.caption)
                                .foregroundColor(profile.index == report.activePDProfile?.index ? .primary : .secondary)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Charging State Section

struct ChargingStateSectionContent: View {
    let report: ChargerReport

    private var stateColor: Color {
        switch report.chargingState {
        case .charging:        return .green
        case .fullyCharged:    return .green
        case .notCharging:     return .secondary
        case .inhibited:       return .red
        case .slowCharging:    return .orange
        case .thermalThrottle: return .orange
        case .unplugged:       return .secondary
        }
    }

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Circle()
                    .fill(stateColor)
                    .frame(width: 8, height: 8)
                Text(report.chargingState.rawValue)
                    .font(.subheadline.bold())
                    .foregroundColor(stateColor)
                Spacer()
            }

            if let current = report.chargingCurrentAmps, current > 0.1 {
                InfoRow(label: "Charge Current", value: String(format: "%.2f A", current))
            }
            if let voltage = report.chargingVoltageVolts, voltage > 0 {
                InfoRow(label: "Target Cell Voltage", value: String(format: "%.3f V", voltage))
            }
            if report.thermallyLimitedSeconds > 0 {
                InfoRow(
                    label: "Thermal Limit Time",
                    value: "\(report.thermallyLimitedSeconds)s",
                    valueColor: .orange
                )
            }
        }
    }
}

// MARK: - Battery Section

struct BatterySectionContent: View {
    let report: ChargerReport

    var body: some View {
        VStack(spacing: 6) {
            if let soc = report.stateOfCharge {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Charge")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        Spacer()
                        Text("\(soc)%")
                            .font(.subheadline.bold())
                    }
                    ProgressView(value: Double(soc), total: 100)
                        .tint(socColor(soc))
                }
            }

            if let health = report.batteryHealthPercent, let rating = report.batteryHealthRating {
                InfoRow(
                    label: "Health",
                    value: String(format: "%.1f%% · %@", health, rating.rawValue),
                    valueColor: rating.color,
                    bold: true
                )
            }

            if let cycles = report.cycleCount {
                InfoRow(label: "Cycle Count", value: "\(cycles)")
            }

            if let pv = report.packVoltageVolts {
                InfoRow(label: "Pack Voltage", value: String(format: "%.3f V", pv))
            }

            // Cell voltages
            if !report.cellVoltagesMillivolts.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Cell Voltages")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Spacer()
                        if let spread = report.cellVoltageSpreadMillivolts {
                            Text("Δ \(spread) mV")
                                .font(.caption)
                                .foregroundColor(report.cellBalanceWarning ? .orange : .secondary)
                        }
                    }

                    HStack(spacing: 8) {
                        ForEach(Array(report.cellVoltagesMillivolts.enumerated()), id: \.offset) { i, mv in
                            VStack(spacing: 2) {
                                Text("C\(i + 1)")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                                Text(String(format: "%.3fV", Double(mv) / 1000.0))
                                    .font(.caption.monospacedDigit())
                            }
                        }
                        Spacer()
                    }
                }
                .padding(.top, 4)
            }
        }
    }

    private func socColor(_ soc: Int) -> Color {
        switch soc {
        case 20...: return .green
        case 10..<20: return .orange
        default: return .red
        }
    }
}

// MARK: - Power Flow Section

struct PowerFlowSectionContent: View {
    let report: ChargerReport

    var body: some View {
        VStack(spacing: 6) {
            if let wall = report.wallPowerWatts {
                InfoRow(label: "Wall Input", value: String(format: "%.1f W", wall), bold: true)
            }
            if let load = report.systemLoadWatts {
                InfoRow(
                    label: "System Load",
                    value: String(format: "%.1f W", load),
                    valueColor: report.isAdapterUnderpowered ? .orange : .primary
                )
            }
            if report.isAdapterUnderpowered {
                HStack(spacing: 4) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundColor(.orange)
                    Text("Load exceeds adapter — battery is supplementing")
                        .font(.caption)
                        .foregroundColor(.orange)
                }
            }
            if let eff = report.efficiencyPercent {
                InfoRow(
                    label: "Efficiency",
                    value: String(format: "%.1f%%", eff),
                    valueColor: report.efficiencyWarning ? .orange : .green
                )
            }
            if let v = report.adapterVoltageVolts, let a = report.adapterCurrentAmps {
                InfoRow(label: "Negotiated Power", value: String(format: "%.0fV × %.2fA = %.0fW", v, a, v * a))
            }
        }
    }
}

// MARK: - Warnings Section

struct WarningsSectionContent: View {
    let warnings: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Warnings", systemImage: "exclamationmark.triangle.fill")
                .font(.caption.weight(.semibold))
                .foregroundColor(.orange)
                .padding(.bottom, 2)

            ForEach(warnings, id: \.self) { warning in
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "circle.fill")
                        .font(.system(size: 4))
                        .foregroundColor(.orange)
                        .padding(.top, 5)
                    Text(warning)
                        .font(.subheadline)
                        .foregroundColor(.orange)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}
