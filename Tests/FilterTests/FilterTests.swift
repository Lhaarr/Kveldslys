import Testing
import Filter

@Test func schedule() {
    for m in 0..<1440 {
        #expect(inSchedule(m, start: 1200, end: 420) == (m >= 1200 || m < 420))
        #expect(inSchedule(m, start: 420, end: 1200) == (420..<1200).contains(m))
        #expect(inSchedule(m, start: 420, end: 420))
    }
}
@Test func gains() {
    #expect(Tint.neutral.gains == [1,1,1])
    #expect(Tint(500,50).gains == [0.5,0,0])
    #expect(Tint(7000,0).gains == [0.15,0.15,0.15])
    var previous: [Float] = [0,0,0]
    for k in stride(from: 500, through: 6500, by: 50) {
        let rgb = Tint(Double(k),100).gains
        #expect(rgb[0] == 1 && rgb[1] >= rgb[2])
        #expect(zip(previous, rgb).allSatisfy { $0 <= $1 })
        previous = rgb
    }
}

import Foundation

@Test func twilight() throws {
    let oslo = Place("Oslo", 59.91, 10.75)
    let tromso = Place("Tromsø", 69.65, 18.96)
    func date(_ s: String) throws -> Date { try Date(s, strategy: .iso8601) }
    let day = try date("2026-12-21T11:00:00Z")
    let dusk = try date("2026-12-21T14:30:00Z")
    let night = try date("2026-12-21T16:00:00Z")
    #expect(oslo.strength(at: day) == 0)
    #expect((0.01...0.99).contains(oslo.strength(at: dusk)))
    #expect(oslo.strength(at: night) == 1)
    #expect(tromso.strength(at: day) > 0)
    let summer = try date("2026-06-21T22:45:00Z")
    #expect(tromso.strength(at: summer) == 0)
    #expect(Tint(1900,65).faded(0) == .neutral)
    #expect(Tint(1900,65).faded(0.5) == Tint(4200,82.5))
}

@Test func hardwareSession() {
    var value = 45
    var saved: Int?
    var device = DeviceOverride<Int>()
    var writes = 0
    func update(_ target: Int?, allow: Bool = true) -> Bool {
        device.reconcile(target: target, read: { value }, write: { next in
            #expect(saved == 45)
            writes += 1
            if allow { value = next }
            return true
        }, matches: ==, save: { saved = $0 })
    }
    #expect(update(100))
    #expect(update(100))
    #expect(writes == 1)
    value = 60
    #expect(update(100))
    #expect(value == 100)
    #expect(!update(nil, allow: false))
    #expect(saved == 45)
    device = DeviceOverride(original: saved)
    #expect(update(nil))
    #expect(value == 45)
    #expect(saved == nil)
}

@Test func unsupportedDriver() {
    var device = DeviceOverride<Bool>()
    let ok = device.reconcile(target: false, read: { nil }, write: { _ in
        Issue.record("Unexpected write")
        return false
    }, matches: ==, save: { _ in Issue.record("Unexpected save") })
    #expect(!ok)
}

@Test func backlightPowerChanges() {
    var level = 45
    var device = DeviceOverride<Int>()
    func update(ac: Bool, requested: Bool = true, active: Bool = true) -> BacklightMode {
        let mode = BacklightMode(requested: requested, filterActive: active, onAC: ac)
        let ok = device.reconcile(target: mode == .fixed ? 100 : nil, read: { level },
                                  write: { level = $0; return true }, matches: ==, save: { _ in })
        #expect(ok)
        return mode
    }
    #expect(update(ac: true, requested: false) == .off)
    #expect(update(ac: true, active: false) == .off)
    #expect(level == 45)
    #expect(update(ac: true) == .fixed)
    #expect(level == 100)
    #expect(update(ac: false) == .paused)
    #expect(level == 45)
    level = 32
    #expect(update(ac: false) == .paused)
    #expect(level == 32)
    #expect(update(ac: true) == .fixed)
    #expect(level == 100)
    #expect(update(ac: true, active: false) == .off)
    #expect(level == 32)
}
