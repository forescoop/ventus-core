import XCTest
@testable import Ventus

final class ForecastWidgetTimelineTests: XCTestCase {
    private func makeSnapshot(subtitle: String? = "Río Negro, Argentina") throws -> (SpotForecast, SharedForecastSnapshot) {
        let forecast = try XCTUnwrap(ForecastPreviewData.forecast)
        let environment = AppEnvironment.preview
        let snapshot = SharedForecastSnapshot.make(
            from: forecast,
            units: DeviceForecastPreferenceProvider().forecastUnitPreferences,
            gridHourStepStore: environment.gridHourStepStore,
            coordinateLocationName: "Bariloche",
            locationSubtitle: subtitle
        )
        let stored = try JSONDecoder().decode(SharedForecastSnapshot.self, from: JSONEncoder().encode(snapshot))
        return (forecast, stored)
    }

    private func date(_ forecast: SpotForecast, hour: Int, minutes: Double = 0) throws -> Date {
        try XCTUnwrap(forecast.forecastDate(hour: String(hour))).addingTimeInterval(minutes * 60)
    }

    func testOneEntryNowAndOnePerForecastHour() throws {
        let (forecast, snapshot) = try makeSnapshot()
        let now = try date(forecast, hour: 26, minutes: 20)
        let entries = ForecastWidgetEntryBuilder.timeline(from: snapshot, environment: .preview, now: now)

        XCTAssertEqual(entries.count, 25)
        XCTAssertEqual(entries.first?.date, now)
        XCTAssertEqual(try entries.dropFirst().map(\.date), try (27...50).map { try date(forecast, hour: $0) })
        XCTAssertTrue(entries.allSatisfy { $0.locationSubtitle == "Río Negro, Argentina" })
        XCTAssertEqual(Set(entries.map(\.locationName)), [snapshot.locationName])
    }

    func testEachEntryShowsItsOwnHour() throws {
        let (forecast, snapshot) = try makeSnapshot()
        let now = try date(forecast, hour: 26, minutes: 20)
        let entries = ForecastWidgetEntryBuilder.timeline(from: snapshot, environment: .preview, now: now)

        for (index, entry) in entries.enumerated() {
            let hour = String(26 + index)
            XCTAssertEqual(entry.temperatureCelsius, try XCTUnwrap(forecast.forecast?.temperature(hh: hour)), accuracy: 0.001)
            XCTAssertEqual(entry.windDirectionDegrees, try XCTUnwrap(forecast.forecast?.windDirection(hh: hour)), accuracy: 0.001)
            XCTAssertEqual(entry.hourly.first?.label, "now".localized)
        }
    }

    func testTodayMovesToTheNextDayAtMidnight() throws {
        let (forecast, snapshot) = try makeSnapshot()
        let calendar = ForecastWidgetEntryBuilder.spotCalendar(for: forecast)
        let start = try date(forecast, hour: 30)
        let midnight = calendar.startOfDay(for: start.addingTimeInterval(24 * 3_600))
        let entries = ForecastWidgetEntryBuilder.timeline(from: snapshot, environment: .preview, now: midnight.addingTimeInterval(-90 * 60))

        for entry in entries {
            XCTAssertEqual(entry.daily.first?.label, "\("today".localized) \(calendar.component(.day, from: entry.date))")
        }
        XCTAssertEqual(Set(entries.compactMap { $0.daily.first?.label }).count, 2)
    }

    func testSnapshotKeepsOnlyTheShownModel() throws {
        let (forecast, snapshot) = try makeSnapshot()
        let decoded = try XCTUnwrap(snapshot.forecast.flatMap(ForecastCacheCodec.decode))
        XCTAssertEqual(decoded.forecasts.map(\.model), [forecast.currentModel])
        XCTAssertEqual(decoded.availableForecastHours, forecast.availableForecastHours)
    }

    func testSnapshotSavedByAnOlderVersionStillShows() throws {
        let (_, snapshot) = try makeSnapshot()
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(snapshot)) as? [String: Any])
        object["forecast"] = nil
        let old = try JSONDecoder().decode(SharedForecastSnapshot.self, from: JSONSerialization.data(withJSONObject: object))
        let entries = ForecastWidgetEntryBuilder.timeline(from: old, environment: .preview)
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries.first?.temperature, old.temperature)
    }

    func testNewSnapshotKeepsTheRegionOnlyForTheSamePlace() throws {
        let (forecast, previous) = try makeSnapshot()
        let same = ForecastWidgetEntryBuilder.snapshot(from: forecast, coordinateLocationName: "Bariloche", replacing: previous, environment: .preview)
        let other = ForecastWidgetEntryBuilder.snapshot(from: forecast, coordinateLocationName: "Ushuaia", replacing: previous, environment: .preview)
        XCTAssertEqual(same.locationSubtitle, "Río Negro, Argentina")
        if other.locationName != previous.locationName { XCTAssertNil(other.locationSubtitle) }
    }
}
