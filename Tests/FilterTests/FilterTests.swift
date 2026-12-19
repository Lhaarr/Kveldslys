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
