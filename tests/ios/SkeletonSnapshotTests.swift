import SwiftUI
import XCTest
@testable import FirstlightIOSControls

@MainActor
final class SkeletonSnapshotTests: XCTestCase {
    func testStaticPlaceholderReservesSpaceForLinesAndScalesWithText() throws {
        func render(lines: Int, size: DynamicTypeSize) throws -> UIImage {
            let view = SkeletonControl(lines: lines, animated: false, label: "Loading", color: .black)
                .frame(width: 240)
                .environment(\.dynamicTypeSize, size)
            return try XCTUnwrap(ImageRenderer(content: view).uiImage)
        }

        let normal = try render(lines: 3, size: .large)
        let single = try render(lines: 1, size: .large)
        XCTAssertGreaterThan(single.size.height, 0)
        XCTAssertGreaterThan(normal.size.height, 3 * single.size.height)
        XCTAssertGreaterThan(try render(lines: 3, size: .accessibility3).size.height, normal.size.height)
    }
}
