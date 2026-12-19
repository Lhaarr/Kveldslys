import AppKit
import Filter

struct Ramp {
    let channels: [[Float]]

    init?(_ id: CGDirectDisplayID) {
        let capacity = CGDisplayGammaTableCapacity(id)
        guard capacity > 1 else { return nil }
        var r = [Float](repeating: 0, count: Int(capacity))
        var g = r, b = r, count: UInt32 = 0
        guard CGGetDisplayTransferByTable(id, capacity, &r, &g, &b, &count) == .success,
              count > 1, count <= capacity else { return nil }
        channels = [r,g,b].map { Array($0.prefix(Int(count))) }
    }

    func write(_ tint: Tint, to id: CGDirectDisplayID) -> Bool {
        let c = zip(channels, tint.gains).map { values, gain in
            values.map { $0 * gain }
        }
        return CGSetDisplayTransferByTable(id, UInt32(c[0].count), c[0], c[1], c[2]) == .success
    }
}

@MainActor final class Displays {
    private var originals: [CGDirectDisplayID: Ramp] = [:]
    private var last: Tint?

    static var active: Set<CGDirectDisplayID> {
        Set(NSScreen.screens.compactMap {
            ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
        })
    }

    func apply(_ tint: Tint, force: Bool = false) -> Bool {
        let ids = Self.active
        guard force || last != tint || (tint != .neutral && ids != Set(originals.keys)) else { return true }
        var success = true
        for id in ids {
            if tint == .neutral && originals[id] == nil { continue }
            guard let ramp = originals[id] ?? Ramp(id) else { success = false; continue }
            guard ramp.write(tint, to: id) else { success = false; continue }
            originals[id] = tint == .neutral ? nil : ramp
        }
        last = success ? tint : nil
        return success
    }
}
