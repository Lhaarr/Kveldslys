public struct Tint: Equatable, Sendable {
    public let kelvin: Double
    public let brightness: Double

    public init(_ kelvin: Double, _ brightness: Double) {
        self.kelvin = min(6500, max(500, kelvin))
        self.brightness = min(100, max(15, brightness))
    }

    public static let neutral = Tint(6500, 100)
    public static let presets = [
        ("Dagslys", neutral), ("Lesing", Tint(5000, 95)),
        ("Ettermiddag", Tint(4200, 90)), ("Solnedgang", Tint(3400, 85)),
        ("Kveld", Tint(2700, 75)), ("Stearinlys", Tint(1900, 65)),
        ("Natt", Tint(500, 50))
    ]

    // Approximate RGB white points, extended to pure red below candlelight.
    public var gains: [Float] {
        let points: [(Double, Double, Double)] = [
            (500, 0, 0), (1000, 0.27, 0), (1900, 0.51, 0),
            (2700, 0.65, 0.34), (3400, 0.75, 0.53),
            (4200, 0.83, 0.69), (5000, 0.9, 0.81), (6500, 1, 1)
        ]
        for (a,b) in zip(points, points.dropFirst()) where kelvin <= b.0 {
            let t = (kelvin - a.0) / (b.0 - a.0)
            return [1, a.1 + t*(b.1-a.1), a.2 + t*(b.2-a.2)]
                .map { Float($0 * brightness / 100) }
        }
        return [1, 1, 1]
    }
}

public func inSchedule(_ minute: Int, start: Int, end: Int) -> Bool {
    start < end ? minute >= start && minute < end : minute >= start || minute < end
}
