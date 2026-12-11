import AppKit
import Observation
import ServiceManagement

enum BoostPreset: Double, CaseIterable, Identifiable {
    case x1_5 = 1.5
    case x2 = 2
    case x4 = 4

    var id: Double { rawValue }
    var label: String { rawValue.formatted(.number.precision(.fractionLength(0...1))) + "×" }
}

/// Turns EDR on (via a 1×1 HDR window per display) and scales each display's
/// gamma table so ordinary SDR content is pushed into the EDR headroom.
@Observable
@MainActor
final class BoostController {
    private(set) var isEnabled: Bool
    private(set) var preset: BoostPreset
    private(set) var onlyWhenPluggedIn: Bool
    private(set) var isOnACPower: Bool
    private(set) var launchAtLogin = false
    /// The boost actually applied (capped by current headroom); nil while not boosting.
    private(set) var appliedBoost: Double?

    /// The user wants it on, and the power condition allows it.
    var isActive: Bool { isEnabled && (!onlyWhenPluggedIn || isOnACPower) }
    var isPausedOnBattery: Bool { isEnabled && onlyWhenPluggedIn && !isOnACPower }

    private enum Keys {
        static let enabled = "enabled"
        static let preset = "preset"
        static let onlyWhenPluggedIn = "onlyWhenPluggedIn"
    }

    @ObservationIgnored private var sessions: [CGDirectDisplayID: DisplaySession] = [:]
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private var powerMonitor: PowerMonitor?

    private var isRunning: Bool { timer != nil }

    init() {
        let defaults = UserDefaults.standard
        defaults.register(defaults: [
            Keys.enabled: true,
            Keys.preset: BoostPreset.x2.rawValue,
            Keys.onlyWhenPluggedIn: false,
        ])
        isEnabled = defaults.bool(forKey: Keys.enabled)
        preset = BoostPreset(rawValue: defaults.double(forKey: Keys.preset)) ?? .x2
        onlyWhenPluggedIn = defaults.bool(forKey: Keys.onlyWhenPluggedIn)
        isOnACPower = PowerMonitor.isOnACPower
        refreshLaunchAtLogin()

        powerMonitor = PowerMonitor { [weak self] onAC in
            guard let self, onAC != self.isOnACPower else { return }
            self.isOnACPower = onAC
            debug("Power source changed: \(onAC ? "AC" : "battery")")
            self.updateRunning()
        }

        observers.append(NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            // Also fires whenever EDR headroom changes, so only reconcile, never restart.
            MainActor.assumeIsolated { self?.reconcileScreens() }
        })
        observers.append(NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                MainActor.assumeIsolated { self?.restartIfRunning() }
            }
        })
    }

    // MARK: User actions

    func setEnabled(_ on: Bool) {
        isEnabled = on
        UserDefaults.standard.set(on, forKey: Keys.enabled)
        updateRunning()
    }

    func setPreset(_ newPreset: BoostPreset) {
        preset = newPreset
        UserDefaults.standard.set(newPreset.rawValue, forKey: Keys.preset)
        if isRunning { tick(force: true) }
    }

    func setOnlyWhenPluggedIn(_ on: Bool) {
        onlyWhenPluggedIn = on
        UserDefaults.standard.set(on, forKey: Keys.onlyWhenPluggedIn)
        updateRunning()
    }

    func refreshLaunchAtLogin() {
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            NSLog("XDRBoost: launch at login change failed: \(error.localizedDescription)")
        }
        refreshLaunchAtLogin()
    }

    // MARK: Lifecycle

    func startIfNeeded() { updateRunning() }
    func shutdown() { stop() }

    private func updateRunning() {
        if isActive, !isRunning { start() } else if !isActive, isRunning { stop() }
    }

    private func restartIfRunning() {
        guard isRunning else { return }
        stop()
        start()
    }

    /// Adds or removes trigger windows when displays are connected, disconnected or moved.
    private func reconcileScreens() {
        guard isRunning else { return }
        let liveIDs = Set(NSScreen.screens.compactMap { $0.supportsEDR ? $0.displayID : nil })
        let gone = sessions.keys.filter { !liveIDs.contains($0) }
        for id in gone {
            sessions[id]?.window.close()
            sessions[id] = nil
        }
        if !gone.isEmpty { CGDisplayRestoreColorSyncSettings() }
        for screen in NSScreen.screens {
            guard let id = screen.displayID, let session = sessions[id] else { continue }
            let origin = NSPoint(x: screen.frame.minX, y: screen.frame.minY)
            if session.window.frame.origin != origin { session.window.setFrameOrigin(origin) }
        }
        start() // picks up any new displays; existing sessions are kept
    }

    private func start() {
        var added = false
        for screen in NSScreen.screens {
            guard let id = screen.displayID, sessions[id] == nil, screen.supportsEDR,
                  let window = EDRTriggerWindow(screen: screen) else { continue }
            window.orderFrontRegardless()
            sessions[id] = DisplaySession(window: window)
            added = true
            debug("Started on \(screen.localizedName) (potential headroom \(screen.maximumPotentialExtendedDynamicRangeColorComponentValue))")
        }

        let firstStart = timer == nil
        if firstStart {
            let t = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.tick(force: false) }
            }
            RunLoop.main.add(t, forMode: .common)
            timer = t
        }
        if added || firstStart { tick(force: true) }
    }

    private func stop() {
        timer?.invalidate()
        timer = nil
        for session in sessions.values { session.window.close() }
        if !sessions.isEmpty {
            CGDisplayRestoreColorSyncSettings()
            debug("Stopped, ColorSync settings restored")
        }
        sessions.removeAll()
        appliedBoost = nil
    }

    // MARK: Gamma

    /// Called every 0.5 s while running. Keeps the boost in line with the
    /// current headroom and reapplies it if macOS reset the gamma table.
    private func tick(force: Bool) {
        var strongest: Float?
        for screen in NSScreen.screens {
            guard let id = screen.displayID, let session = sessions[id],
                  var current = GammaTable.current(for: id) else { continue }

            // Headroom grows as macOS ramps EDR up and changes with the brightness keys.
            let headroom = Float(screen.maximumExtendedDynamicRangeColorComponentValue)
            let factor = max(1, min(Float(preset.rawValue), headroom))

            var mustApply = force
            // First run, or something else (sleep, Night Shift, ColorSync) replaced our table.
            if session.base == nil || !(session.lastApplied?.isClose(to: current) ?? false) {
                if current.maxValue > 1.0001 {
                    // A leftover boosted table: start from the real profile instead.
                    CGDisplayRestoreColorSyncSettings()
                    current = GammaTable.current(for: id) ?? current
                }
                session.base = current
                mustApply = true
            }

            if mustApply || abs(factor - session.appliedFactor) > 0.005, let base = session.base {
                let boosted = base.scaled(by: factor)
                boosted.apply(to: id)
                session.lastApplied = GammaTable.current(for: id) ?? boosted
                session.appliedFactor = factor
                debug("\(screen.localizedName): headroom \(headroom), applied \(factor)×")
            }
            strongest = max(strongest ?? 0, session.appliedFactor)
        }

        // Only publish visible changes, so the menu doesn't redraw on every headroom step.
        let newValue = strongest.map(Double.init)
        if let newValue, let old = appliedBoost, abs(newValue - old) < 0.05 { return }
        if newValue != appliedBoost { appliedBoost = newValue }
    }
}

@MainActor
private final class DisplaySession {
    let window: EDRTriggerWindow
    var base: GammaTable?
    var lastApplied: GammaTable?
    var appliedFactor: Float = 1

    init(window: EDRTriggerWindow) {
        self.window = window
    }
}

func debug(_ message: @autoclosure () -> String) {
    guard ProcessInfo.processInfo.environment["XDRBOOST_DEBUG"] != nil else { return }
    FileHandle.standardError.write(Data("[XDRBoost] \(message())\n".utf8))
}

extension NSScreen {
    var displayID: CGDirectDisplayID? {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)
            .map { CGDirectDisplayID($0.uint32Value) }
    }

    var supportsEDR: Bool {
        maximumPotentialExtendedDynamicRangeColorComponentValue > 1.0
    }
}
