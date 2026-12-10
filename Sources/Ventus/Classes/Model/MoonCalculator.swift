import Foundation

public enum MoonCalculator {
    public enum Event: Sendable {
        case rise
        case set
    }

    public static func phaseAngle(at date: Date) -> Double {
        let d = daysSinceEpoch(date)
        return normalized(moon(d).longitude - sun(d).longitude)
    }

    public static func illumination(phaseAngle: Double) -> Double {
        (1 - cos(phaseAngle * .pi / 180)) / 2
    }

    public static func phaseName(phaseAngle: Double) -> String {
        switch normalized(phaseAngle) {
        case 22.5..<67.5: "Waxing Crescent"
        case 67.5..<112.5: "First Quarter"
        case 112.5..<157.5: "Waxing Gibbous"
        case 157.5..<202.5: "Full Moon"
        case 202.5..<247.5: "Waning Gibbous"
        case 247.5..<292.5: "Third Quarter"
        case 292.5..<337.5: "Waning Crescent"
        default: "New Moon"
        }
    }

    public static func nextEvent(_ event: Event, after start: Date, latitude: Double, longitude: Double, limitDays: Double = 2) -> Date? {
        let step: TimeInterval = 600
        let end = start.addingTimeInterval(limitDays * 86_400)
        var previousTime = start
        var previous = altitudeAboveRiseSetHorizon(at: start, latitude: latitude, longitude: longitude)
        while previousTime < end {
            let time = min(previousTime.addingTimeInterval(step), end)
            let value = altitudeAboveRiseSetHorizon(at: time, latitude: latitude, longitude: longitude)
            let crosses = event == .rise ? (previous < 0 && value >= 0) : (previous >= 0 && value < 0)
            if crosses {
                return refine(event, from: previousTime, to: time, latitude: latitude, longitude: longitude)
            }
            previousTime = time
            previous = value
        }
        return nil
    }

    static func altitudeAboveRiseSetHorizon(at date: Date, latitude: Double, longitude: Double) -> Double {
        let d = daysSinceEpoch(date)
        let position = moon(d)
        let obliquity = (23.4393 - 3.563e-7 * d) * radians
        let lon = position.longitude * radians
        let lat = position.latitude * radians
        let x = cos(lon) * cos(lat)
        let y = sin(lon) * cos(lat) * cos(obliquity) - sin(lat) * sin(obliquity)
        let z = sin(lon) * cos(lat) * sin(obliquity) + sin(lat) * cos(obliquity)
        let rightAscension = atan2(y, x)
        let declination = atan2(z, sqrt(x * x + y * y))
        let siderealTime = normalized(280.46061837 + 360.98564736629 * (julianDay(date) - 2_451_545) + longitude) * radians
        let hourAngle = siderealTime - rightAscension
        let phi = latitude * radians
        let geocentric = asin(sin(phi) * sin(declination) + cos(phi) * cos(declination) * cos(hourAngle))
        let parallax = asin(1 / position.distance)
        let topocentric = geocentric - parallax * cos(geocentric)
        let semidiameter = asin(0.272_5 / position.distance)
        let refraction = 34.0 / 60 * radians
        return (topocentric + semidiameter + refraction) / radians
    }

    private static let radians = Double.pi / 180

    private static func refine(_ event: Event, from start: Date, to end: Date, latitude: Double, longitude: Double) -> Date {
        var low = start
        var high = end
        while high.timeIntervalSince(low) > 1 {
            let middle = low.addingTimeInterval(high.timeIntervalSince(low) / 2)
            let above = altitudeAboveRiseSetHorizon(at: middle, latitude: latitude, longitude: longitude) >= 0
            if above == (event == .rise) {
                high = middle
            } else {
                low = middle
            }
        }
        return low.addingTimeInterval(high.timeIntervalSince(low) / 2)
    }

    private static func julianDay(_ date: Date) -> Double {
        date.timeIntervalSince1970 / 86_400 + 2_440_587.5
    }

    private static func daysSinceEpoch(_ date: Date) -> Double {
        julianDay(date) - 2_451_543.5
    }

    private static func normalized(_ degrees: Double) -> Double {
        let value = degrees.truncatingRemainder(dividingBy: 360)
        return value < 0 ? value + 360 : value
    }

    private struct SunPosition {
        let longitude: Double
        let meanAnomaly: Double
        let meanLongitude: Double
    }

    private struct MoonPosition {
        let longitude: Double
        let latitude: Double
        let distance: Double
    }

    private static func sun(_ d: Double) -> SunPosition {
        let w = 282.9404 + 4.70935e-5 * d
        let e = 0.016_709 - 1.151e-9 * d
        let m = normalized(356.0470 + 0.985_600_258_5 * d)
        let eccentricAnomaly = m + e / radians * sin(m * radians) * (1 + e * cos(m * radians))
        let xv = cos(eccentricAnomaly * radians) - e
        let yv = sqrt(1 - e * e) * sin(eccentricAnomaly * radians)
        let v = atan2(yv, xv) / radians
        return SunPosition(longitude: normalized(v + w), meanAnomaly: m, meanLongitude: normalized(m + w))
    }

    private static func moon(_ d: Double) -> MoonPosition {
        let n = normalized(125.1228 - 0.052_953_808_3 * d)
        let i = 5.1454
        let w = normalized(318.0634 + 0.164_357_322_3 * d)
        let a = 60.2666
        let e = 0.054_900
        let m = normalized(115.3654 + 13.064_992_950_9 * d)

        var eccentricAnomaly = m + e / radians * sin(m * radians) * (1 + e * cos(m * radians))
        for _ in 0..<5 {
            eccentricAnomaly -= (eccentricAnomaly - e / radians * sin(eccentricAnomaly * radians) - m) / (1 - e * cos(eccentricAnomaly * radians))
        }
        let xv = a * (cos(eccentricAnomaly * radians) - e)
        let yv = a * sqrt(1 - e * e) * sin(eccentricAnomaly * radians)
        let v = atan2(yv, xv) / radians
        var r = sqrt(xv * xv + yv * yv)

        let vw = (v + w) * radians
        let xh = r * (cos(n * radians) * cos(vw) - sin(n * radians) * sin(vw) * cos(i * radians))
        let yh = r * (sin(n * radians) * cos(vw) + cos(n * radians) * sin(vw) * cos(i * radians))
        let zh = r * sin(vw) * sin(i * radians)
        var longitude = atan2(yh, xh) / radians
        var latitude = atan2(zh, sqrt(xh * xh + yh * yh)) / radians

        let sun = sun(d)
        let ms = sun.meanAnomaly * radians
        let mm = m * radians
        let lm = normalized(m + w + n)
        let dd = (lm - sun.meanLongitude) * radians
        let f = (lm - n) * radians

        longitude += -1.274 * sin(mm - 2 * dd)
            + 0.658 * sin(2 * dd)
            - 0.186 * sin(ms)
            - 0.059 * sin(2 * mm - 2 * dd)
            - 0.057 * sin(mm - 2 * dd + ms)
            + 0.053 * sin(mm + 2 * dd)
            + 0.046 * sin(2 * dd - ms)
            + 0.041 * sin(mm - ms)
            - 0.035 * sin(dd)
            - 0.031 * sin(mm + ms)
            - 0.015 * sin(2 * f - 2 * dd)
            + 0.011 * sin(mm - 4 * dd)
        latitude += -0.173 * sin(f - 2 * dd)
            - 0.055 * sin(mm - f - 2 * dd)
            - 0.046 * sin(mm + f - 2 * dd)
            + 0.033 * sin(f + 2 * dd)
            + 0.017 * sin(2 * mm + f)
        r += -0.58 * cos(mm - 2 * dd) - 0.46 * cos(2 * dd)

        return MoonPosition(longitude: normalized(longitude), latitude: latitude, distance: r)
    }
}
