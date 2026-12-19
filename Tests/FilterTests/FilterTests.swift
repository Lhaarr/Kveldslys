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
