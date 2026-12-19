import Foundation
import IOKit.ps

enum Power {
    static var onAC: Bool {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let source = IOPSGetProvidingPowerSourceType(snapshot)?.takeUnretainedValue()
        else { return false }
        return source as String == kIOPSACPowerValue
    }

    // The main run loop retains the source for the lifetime of the app.
    static func observe() {
        guard let source = IOPSNotificationCreateRunLoopSource({ _ in
            Task { @MainActor in
                if Model.shared.fixedLight { Model.shared.refresh() }
            }
        }, nil)?.takeRetainedValue() else { return }
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
    }
}
