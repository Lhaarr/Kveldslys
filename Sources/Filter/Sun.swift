import Foundation

public struct Place: Codable, Sendable {
    public let name: String
    public let latitude: Double
    public let longitude: Double

    public init(_ name: String, _ latitude: Double, _ longitude: Double) {
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
    }

    // NOAA fractional-year approximation. UTC keeps DST out of the solar angle.
    public func elevation(at date: Date) -> Double {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        let day = utc.ordinality(of: .day, in: .year, for: date) ?? 1
        let minutes = date.timeIntervalSince(utc.startOfDay(for: date)) / 60
        let year = Double(utc.range(of: .day, in: .year, for: date)?.count ?? 365)
        let g = 2 * Double.pi / year * (Double(day - 1) + minutes / 1440 - 0.5)
        let eq = 229.18 * (0.000075 + 0.001868*cos(g) - 0.032077*sin(g)
                           - 0.014615*cos(2*g) - 0.040849*sin(2*g))
        let dec = 0.006918 - 0.399912*cos(g) + 0.070257*sin(g)
            - 0.006758*cos(2*g) + 0.000907*sin(2*g)
            - 0.002697*cos(3*g) + 0.00148*sin(3*g)
        let rad = Double.pi / 180
        let hour = ((minutes + eq) / 4 + longitude - 180) * rad
        let lat = latitude * rad
        let sine = sin(lat)*sin(dec) + cos(lat)*cos(dec)*cos(hour)
        return asin(min(1, max(-1, sine))) / rad
    }

    public func strength(at date: Date) -> Double {
        // Sunset to end of civil twilight, reversed at dawn.
        let t = min(1, max(0, (-0.833 - elevation(at: date)) / (6 - 0.833)))
        return t*t*(3-2*t)
    }
}

extension Tint {
    public func faded(_ strength: Double) -> Tint {
        let t = min(1, max(0, strength))
        return Tint(6500 + (kelvin - 6500)*t, 100 + (brightness - 100)*t)
    }
}
