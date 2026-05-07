import SwiftUI

struct MenuBarView: View {
    @ObservedObject var monitor: BatteryMonitor

    private var report: ChargerReport {
        ChargerAnalyzer.analyze(monitor.batteryState)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                // Header
                HeaderView(report: report)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)

                Divider()

                // Charger section
                SectionView(title: "Charger", systemImage: "powerplug.fill") {
                    ChargerSectionContent(report: report)
                }

                Divider()

                // Charging state section
                SectionView(title: "Charging State", systemImage: "bolt.circle") {
                    ChargingStateSectionContent(report: report)
                }

                Divider()

                // Battery health section
                SectionView(title: "Battery", systemImage: "battery.100percent") {
                    BatterySectionContent(report: report)
                }

                Divider()

                // Power flow section
                SectionView(title: "Power Flow", systemImage: "waveform.path.ecg") {
                    PowerFlowSectionContent(report: report)
                }

                // Warnings
                if !report.warnings.isEmpty {
                    Divider()
                    WarningsSectionContent(warnings: report.warnings)
                }

                Divider()

                // Footer
                FooterView(report: report, monitor: monitor)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
            }
        }
        .frame(width: 320)
        .background(Color(NSColor.windowBackgroundColor))
    }
}

// MARK: - Header

struct HeaderView: View {
    let report: ChargerReport

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: report.isPluggedIn ? "bolt.fill" : "bolt.slash.fill")
                .font(.title2)
                .foregroundColor(report.qualityColor.color)

            VStack(alignment: .leading, spacing: 2) {
                Text(report.isPluggedIn ? report.chargingProtocol.rawValue : "Not Connected")
                    .font(.headline)
                Text(report.quality.rawValue)
                    .font(.subheadline)
                    .foregroundColor(report.qualityColor.color)
            }

            Spacer()

            if let soc = report.stateOfCharge {
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(soc)%")
                        .font(.title2.bold())
                    Text(report.chargingState.rawValue)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
    }
}

// MARK: - Footer

struct FooterView: View {
    let report: ChargerReport
    let monitor: BatteryMonitor

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.timeStyle = .medium
        return f
    }()

    var body: some View {
        HStack {
            Text("Updated \(Self.timeFormatter.string(from: report.timestamp))")
                .font(.caption2)
                .foregroundColor(.secondary)
            Spacer()
            Button("Refresh") { monitor.refresh() }
                .buttonStyle(.plain)
                .font(.caption)
                .foregroundColor(.accentColor)
            Divider().frame(height: 12)
            Button("Quit") { NSApp.terminate(nil) }
                .buttonStyle(.plain)
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }
}
