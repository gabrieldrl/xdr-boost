import Foundation
import IOKit.ps

/// Reports whether the Mac is running on AC power and notifies on changes.
@MainActor
final class PowerMonitor {
    private let onChange: (Bool) -> Void
    private var source: CFRunLoopSource?

    static var isOnACPower: Bool {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let type = IOPSGetProvidingPowerSourceType(snapshot)?.takeUnretainedValue()
        else { return true } // Desktops without a battery report nothing: treat as AC.
        return (type as String) == kIOPMACPowerKey
    }

    init(onChange: @escaping (Bool) -> Void) {
        self.onChange = onChange
        let context = Unmanaged.passUnretained(self).toOpaque()
        let callback: IOPowerSourceCallbackType = { context in
            guard let context else { return }
            let monitor = Unmanaged<PowerMonitor>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { monitor.onChange(PowerMonitor.isOnACPower) }
        }
        if let source = IOPSNotificationCreateRunLoopSource(callback, context)?.takeRetainedValue() {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
            self.source = source
        }
    }
}
