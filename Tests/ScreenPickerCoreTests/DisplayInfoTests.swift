import XCTest
@testable import ScreenPickerCore

final class DisplayInfoTests: XCTestCase {
    func testExternalDisplayNameIncludesSerialNumber() {
        let display = DisplayInfo(
            identifier: "display-42",
            serialID: "s123",
            typeDescription: "27 inch external screen",
            isBuiltIn: false,
            isEnabled: true
        )

        XCTAssertEqual(display.displayName, "27 inch external screen (s123)")
    }

    func testBuiltInDisplayNameDoesNotAddSerialNumber() {
        let display = DisplayInfo(
            identifier: "display-1",
            serialID: "s1",
            typeDescription: "MacBook built in screen",
            isBuiltIn: true,
            isEnabled: true
        )

        XCTAssertEqual(display.displayName, "MacBook built in screen")
    }
}
