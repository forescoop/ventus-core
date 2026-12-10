import XCTest
@testable import Ventus

final class MoonCalculatorTests: XCTestCase {
    private struct Reference {
        let time: Int
        let phaseAngle: Double
        let name: String
        let place: String
        let latitude: Double
        let longitude: Double
        let rise: Int?
        let set: Int?
    }

    private let references: [Reference] = [
        Reference(time: 1767225600, phaseAngle: 146.142, name: "Waxing Gibbous", place: "Bariloche", latitude: -41.13, longitude: -71.31, rise: 1767309097, set: 1767250116),
        Reference(time: 1768366800, phaseAngle: 308.654, name: "Waning Crescent", place: "Quito", latitude: -0.18, longitude: -78.47, rise: 1768376560, set: 1768421249),
        Reference(time: 1769508000, phaseAngle: 106.002, name: "First Quarter", place: "Tokyo", latitude: 35.68, longitude: 139.69, rise: 1769568760, set: 1769533556),
        Reference(time: 1770649200, phaseAngle: 271.030, name: "Third Quarter", place: "Reykjavik", latitude: 64.15, longitude: -21.94, rise: 1770706774, set: 1770712696),
        Reference(time: 1771790400, phaseAngle: 67.805, name: "First Quarter", place: "Bariloche", latitude: -41.13, longitude: -71.31, rise: 1771867590, set: 1771811988),
        Reference(time: 1772931600, phaseAngle: 233.212, name: "Waning Gibbous", place: "Quito", latitude: -0.18, longitude: -78.47, rise: 1772937659, set: 1772982221),
        Reference(time: 1774072800, phaseAngle: 29.012, name: "Waxing Crescent", place: "Tokyo", latitude: 35.68, longitude: 139.69, rise: 1774130946, set: 1774092627),
        Reference(time: 1775214000, phaseAngle: 195.688, name: "Full Moon", place: "Reykjavik", latitude: 64.15, longitude: -21.94, rise: 1775259047, set: 1775282308),
        Reference(time: 1776355200, phaseAngle: 348.726, name: "New Moon", place: "Bariloche", latitude: -41.13, longitude: -71.31, rise: 1776425393, set: 1776375072),
        Reference(time: 1777496400, phaseAngle: 159.150, name: "Full Moon", place: "Quito", latitude: -0.18, longitude: -78.47, rise: 1777499284, set: 1777543733),
        Reference(time: 1778637600, phaseAngle: 308.767, name: "Waning Crescent", place: "Tokyo", latitude: 35.68, longitude: 139.69, rise: 1778693378, set: 1778650455),
        Reference(time: 1779778800, phaseAngle: 123.502, name: "Waxing Gibbous", place: "Reykjavik", latitude: 64.15, longitude: -21.94, rise: 1779815292, set: 1779849668),
        Reference(time: 1780920000, phaseAngle: 270.994, name: "Third Quarter", place: "Bariloche", latitude: -41.13, longitude: -71.31, rise: 1780983027, set: 1780938542),
        Reference(time: 1782061200, phaseAngle: 87.559, name: "First Quarter", place: "Quito", latitude: -0.18, longitude: -78.47, rise: 1782061415, set: 1782105839),
        Reference(time: 1783202400, phaseAngle: 235.125, name: "Waning Gibbous", place: "Tokyo", latitude: 35.68, longitude: 139.69, rise: 1783256778, set: 1783210149),
        Reference(time: 1784343600, phaseAngle: 49.995, name: "Waxing Crescent", place: "Reykjavik", latitude: 64.15, longitude: -21.94, rise: 1784371462, set: 1784416610),
        Reference(time: 1785484800, phaseAngle: 199.639, name: "Full Moon", place: "Bariloche", latitude: -41.13, longitude: -71.31, rise: 1785542869, set: 1785502673),
        Reference(time: 1786626000, phaseAngle: 10.784, name: "New Moon", place: "Quito", latitude: -0.18, longitude: -78.47, rise: 1786711621, set: 1786666914),
        Reference(time: 1787767200, phaseAngle: 163.362, name: "Full Moon", place: "Tokyo", latitude: 35.68, longitude: 139.69, rise: 1787820490, set: 1787770275),
        Reference(time: 1788908400, phaseAngle: 331.592, name: "Waning Crescent", place: "Reykjavik", latitude: 64.15, longitude: -21.94, rise: 1788924637, set: 1788983873),
        Reference(time: 1790049600, phaseAngle: 126.256, name: "Waxing Gibbous", place: "Bariloche", latitude: -41.13, longitude: -71.31, rise: 1790102100, set: 1790066258),
        Reference(time: 1791190800, phaseAngle: 293.729, name: "Waning Crescent", place: "Quito", latitude: -0.18, longitude: -78.47, rise: 1791272497, set: 1791227641),
        Reference(time: 1792332000, phaseAngle: 88.991, name: "First Quarter", place: "Tokyo", latitude: 35.68, longitude: 139.69, rise: 1792383316, set: 1792419782),
        Reference(time: 1793473200, phaseAngle: 256.148, name: "Third Quarter", place: "Reykjavik", latitude: 64.15, longitude: -21.94, rise: 1793478156, set: 1793551109),
    ]

    func testPhaseMatchesTheReferenceEngine() {
        for reference in references {
            let date = Date(timeIntervalSince1970: TimeInterval(reference.time))
            let angle = MoonCalculator.phaseAngle(at: date)
            var difference = abs(angle - reference.phaseAngle).truncatingRemainder(dividingBy: 360)
            difference = min(difference, 360 - difference)
            XCTAssertLessThan(difference, 0.2, "\(reference.time)")
            XCTAssertEqual(MoonCalculator.illumination(phaseAngle: angle), MoonCalculator.illumination(phaseAngle: reference.phaseAngle), accuracy: 0.002)
            XCTAssertEqual(MoonCalculator.phaseName(phaseAngle: angle), reference.name, "\(reference.time)")
        }
    }

    func testRiseAndSetMatchTheReferenceEngine() {
        for reference in references {
            let date = Date(timeIntervalSince1970: TimeInterval(reference.time))
            let tolerance: TimeInterval = abs(reference.latitude) > 60 ? 300 : 120
            for (event, expected) in [(MoonCalculator.Event.rise, reference.rise), (.set, reference.set)] {
                let found = MoonCalculator.nextEvent(event, after: date, latitude: reference.latitude, longitude: reference.longitude)
                XCTAssertEqual(found == nil, expected == nil, "\(reference.place) \(reference.time) \(event)")
                if let found, let expected {
                    XCTAssertEqual(found.timeIntervalSince1970, TimeInterval(expected), accuracy: tolerance, "\(reference.place) \(reference.time) \(event)")
                }
            }
        }
    }

    func testPhaseNamesAndIllumination() {
        XCTAssertEqual(MoonCalculator.phaseName(phaseAngle: 0), "New Moon")
        XCTAssertEqual(MoonCalculator.phaseName(phaseAngle: 359), "New Moon")
        XCTAssertEqual(MoonCalculator.phaseName(phaseAngle: 45), "Waxing Crescent")
        XCTAssertEqual(MoonCalculator.phaseName(phaseAngle: 90), "First Quarter")
        XCTAssertEqual(MoonCalculator.phaseName(phaseAngle: 180), "Full Moon")
        XCTAssertEqual(MoonCalculator.phaseName(phaseAngle: 270), "Third Quarter")
        XCTAssertEqual(MoonCalculator.phaseName(phaseAngle: 315), "Waning Crescent")
        XCTAssertEqual(MoonCalculator.illumination(phaseAngle: 0), 0, accuracy: 1e-9)
        XCTAssertEqual(MoonCalculator.illumination(phaseAngle: 90), 0.5, accuracy: 1e-9)
        XCTAssertEqual(MoonCalculator.illumination(phaseAngle: 180), 1, accuracy: 1e-9)
    }
}
