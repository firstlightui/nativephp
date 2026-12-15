import SwiftUI
import UIKit
import XCTest

@testable import FirstlightIOSControls

@MainActor
final class ChipBarRendererTests: XCTestCase {
    func testDistanceIsCappedAndSkippedWhenTinyReducedAssistedOrTouched() {
        XCTAssertEqual(ChipBarPeek.distance(remaining: 300, reduceMotion: false, assistiveTechnology: false, touched: false), 48)
        XCTAssertEqual(ChipBarPeek.distance(remaining: 30, reduceMotion: false, assistiveTechnology: false, touched: false), 30)
        XCTAssertNil(ChipBarPeek.distance(remaining: 6, reduceMotion: false, assistiveTechnology: false, touched: false))
        XCTAssertNil(ChipBarPeek.distance(remaining: 300, reduceMotion: true, assistiveTechnology: false, touched: false))
        XCTAssertNil(ChipBarPeek.distance(remaining: 300, reduceMotion: false, assistiveTechnology: true, touched: false))
        XCTAssertNil(ChipBarPeek.distance(remaining: 300, reduceMotion: false, assistiveTechnology: false, touched: true))
    }

    func testEachTokenPeeksOncePerProcess() {
        XCTAssertFalse(ChipBarPeek.claim(""))
        XCTAssertTrue(ChipBarPeek.claim("ios-claim-twice"))
        XCTAssertFalse(ChipBarPeek.claim("ios-claim-twice"))
    }

    /// Four 160pt chips on a 402pt screen. XCTest's host does not advance
    /// SwiftUI's animated scrolls, so this checks the peek starts after its
    /// delay; the Showcase recording checks the motion itself.
    func testPeekStartsAfterItsDelay() throws {
        let (window, scrollView) = try host(token: "ios-peek")
        defer { window.isHidden = true }

        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        XCTAssertEqual(scrollView.contentOffset.x, 0, accuracy: 0.5, "waits before peeking")
        XCTAssertFalse(ChipBarPeek.claim("ios-peek"), "the bar claimed its token")
    }

    func testTheSameTokenDoesNotPeekAgainInANewView() throws {
        XCTAssertTrue(ChipBarPeek.claim("ios-already-peeked"))
        let (window, scrollView) = try host(token: "ios-already-peeked")
        defer { window.isHidden = true }

        let deadline = Date().addingTimeInterval(1.5)
        while Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
            XCTAssertEqual(scrollView.contentOffset.x, 0, accuracy: 0.5)
        }
    }

    private func host(token: String) throws -> (UIWindow, UIScrollView) {
        let bar = FirstlightChipBar(accessibilityLabel: "Bill details", peekToken: token) {
            ForEach(["DOS", "Provider", "Fee schedule", "Referral"], id: \.self) { label in
                Text(label).frame(width: 160, height: 44)
            }
        }
        let host = UIHostingController(rootView: bar.frame(width: 402, height: 60))
        let window = makeWindow()
        window.rootViewController = host
        window.makeKeyAndVisible()
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))

        return (window, try XCTUnwrap(firstScrollView(in: host.view)))
    }

    private func makeWindow() -> UIWindow {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        let window = scene.map(UIWindow.init(windowScene:)) ?? UIWindow()
        window.frame = CGRect(x: 0, y: 0, width: 402, height: 200)
        return window
    }

    private func firstScrollView(in view: UIView) -> UIScrollView? {
        if let scrollView = view as? UIScrollView { return scrollView }
        for subview in view.subviews {
            if let found = firstScrollView(in: subview) { return found }
        }
        return nil
    }
}
