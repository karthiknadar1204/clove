import Foundation
import CoreGraphics
import Testing
@testable import MorrowCore

struct PopoverGeometryTests {
    @Test(arguments: [CGSize(width: 1440, height: 850), CGSize(width: 800, height: 550), CGSize(width: 320, height: 480)])
    func fitsAvailableDisplay(_ available: CGSize) {
        let size = PopoverGeometry.size(available: available, preferredHeight: 727)
        #expect(size.width <= available.width - 16)
        #expect(size.height <= available.height - 24)
        #expect(size.width <= 432)
    }

    @Test(arguments: [CGRect(x: -1920, y: 0, width: 1920, height: 1080),
                      CGRect(x: 0, y: 1080, width: 1440, height: 900),
                      CGRect(x: 1920, y: -480, width: 1280, height: 720)])
    func companionFitsDisplaysWithDifferentOrigins(_ visible: CGRect) {
        let frame = CGRect(x: 1700, y: 800, width: 680, height: 800)
        let result = PopoverGeometry.clampedFrame(frame, to: visible)
        #expect(visible.contains(result))
    }
}
