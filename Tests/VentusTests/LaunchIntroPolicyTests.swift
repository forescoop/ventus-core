#if !os(watchOS)
import XCTest
@testable import Ventus

final class LaunchIntroPolicyTests: XCTestCase {
    func testPlaysOnlyOnAFreshStart() {
        XCTAssertTrue(LaunchIntroPolicy.shouldPlay(playedInProcess: false, reduceMotion: false, hasVideo: true))
    }

    func testSkipsWhenReturningOrRestoredBySystem() {
        XCTAssertFalse(LaunchIntroPolicy.shouldPlay(playedInProcess: true, reduceMotion: false, hasVideo: true))
    }

    func testReduceMotionAndMissingVideoSkip() {
        XCTAssertFalse(LaunchIntroPolicy.shouldPlay(playedInProcess: false, reduceMotion: true, hasVideo: true))
        XCTAssertFalse(LaunchIntroPolicy.shouldPlay(playedInProcess: false, reduceMotion: false, hasVideo: false))
    }
}
#endif
