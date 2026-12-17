import XCTest
@testable import Ventus

final class ForecastProviderLogoTests: XCTestCase {
    private let link = URL(string: "https://example.com")!
    private let light = URL(string: "https://example.com/light.png")!
    private let dark = URL(string: "https://example.com/dark.png")!
    private let legal = URL(string: "https://example.com/legal")!

    func testBundledLogosKeepTheirImages() async {
        let logo = ForecastProviderLogo(imageName: "logo", darkImageName: "logo-dark", bundle: .main, link: link, accessibilityLabel: "Bundled")
        XCTAssertFalse(logo.isRemote)
        XCTAssertEqual(logo.imageName(isDark: false), "logo")
        XCTAssertEqual(logo.imageName(isDark: true), "logo-dark")
        let remote = await logo.loadRemote()
        XCTAssertNil(remote)
        XCTAssertEqual(logo.destination(for: nil), link)
    }

    func testABundledLogoWithoutADarkImageUsesTheLightOne() {
        let logo = ForecastProviderLogo(imageName: "logo", bundle: .main, link: link, accessibilityLabel: "Bundled")
        XCTAssertEqual(logo.imageName(isDark: true), "logo")
    }

    func testABundledLogoCanCarryATitle() {
        XCTAssertNil(ForecastProviderLogo(imageName: "logo", bundle: .main, link: link, accessibilityLabel: "Bundled").title)
        XCTAssertEqual(ForecastProviderLogo(imageName: "logo", bundle: .main, link: link, accessibilityLabel: "Bundled", title: "Name").title, "Name")
        XCTAssertNil(ForecastProviderLogo(link: link, accessibilityLabel: "Remote") { nil }.title)
    }

    func testRemoteLogosLoadTheirURLs() async {
        let expected = ForecastProviderRemoteLogo(lightURL: light, darkURL: dark, link: legal)
        let logo = ForecastProviderLogo(link: link, accessibilityLabel: "Remote") { expected }
        XCTAssertTrue(logo.isRemote)
        XCTAssertNil(logo.imageName(isDark: false))
        let loaded = await logo.loadRemote()
        XCTAssertEqual(loaded, expected)
        XCTAssertEqual(loaded?.imageURL(isDark: false), light)
        XCTAssertEqual(loaded?.imageURL(isDark: true), dark)
        XCTAssertEqual(logo.destination(for: loaded), legal)
    }

    func testARemoteLogoWithoutADarkImageOrLinkFallsBack() {
        let remote = ForecastProviderRemoteLogo(lightURL: light)
        let logo = ForecastProviderLogo(link: link, accessibilityLabel: "Remote") { remote }
        XCTAssertEqual(remote.imageURL(isDark: true), light)
        XCTAssertEqual(logo.destination(for: remote), link)
    }

    func testAFailedRemoteLogoKeepsTheLink() async {
        let logo = ForecastProviderLogo(link: link, accessibilityLabel: "Remote") { nil }
        let loaded = await logo.loadRemote()
        XCTAssertNil(loaded)
        XCTAssertEqual(logo.destination(for: loaded), link)
        XCTAssertNil(logo.imageName(isDark: true))
    }
}
