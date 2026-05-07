import AppKit
import SwiftUI

class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private let monitor = BatteryMonitor()

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Create status bar item
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        // Build popover
        popover = NSPopover()
        popover.contentSize = NSSize(width: 320, height: 480)
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(
            rootView: MenuBarView(monitor: monitor)
        )

        // Start monitoring
        monitor.start()

        // Wire up button
        if let button = statusItem.button {
            button.action = #selector(togglePopover(_:))
            button.target = self
        }

        // Sync icon whenever state changes
        monitor.$batteryState
            .receive(on: RunLoop.main)
            .sink { [weak self] state in
                self?.updateStatusIcon(state: state)
            }
            .store(in: &cancellables)
    }

    private var cancellables = Set<AnyCancellable>()

    @objc func togglePopover(_ sender: NSStatusBarButton) {
        if popover.isShown {
            popover.performClose(sender)
        } else {
            if let button = statusItem.button {
                popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
                popover.contentViewController?.view.window?.makeKey()
            }
        }
    }

    private func updateStatusIcon(state: BatteryState?) {
        guard let button = statusItem.button else { return }
        let report = ChargerAnalyzer.analyze(state)

        // Build icon: embed quality color directly into the symbol configuration
        // so it is NOT affected by contentTintColor or the menu bar's default rendering.
        let symbolName = report.isPluggedIn ? "bolt.fill" : "bolt.slash.fill"
        let qualityColor = report.qualityColor.nsColor
        let config = NSImage.SymbolConfiguration(pointSize: 13, weight: .medium)
            .applying(NSImage.SymbolConfiguration(paletteColors: [qualityColor]))
        let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)?
            .withSymbolConfiguration(config)
        button.image = image

        // Clear contentTintColor — it overrides both the icon and title uniformly,
        // which breaks the menu bar's own dark/light adaptive rendering.
        button.contentTintColor = nil

        // Wattage label: use NSAttributedString with labelColor so it
        // automatically flips between black (light mode) and white (dark mode).
        if report.isPluggedIn, let watts = report.adapterWatts {
            let attrs: [NSAttributedString.Key: Any] = [
                .foregroundColor: NSColor.labelColor,
                .font: NSFont.systemFont(ofSize: 12, weight: .regular)
            ]
            button.attributedTitle = NSAttributedString(string: " \(watts)W", attributes: attrs)
            button.imagePosition = .imageLeft
        } else {
            button.attributedTitle = NSAttributedString(string: "")
            button.imagePosition = .imageOnly
        }
    }
}

// Combine import
import Combine
