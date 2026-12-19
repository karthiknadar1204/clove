import Foundation
import CoreGraphics

public enum PopoverGeometry {
    public static func size(available: CGSize, preferredHeight: Double) -> CGSize {
        CGSize(width: max(1, min(432, available.width - 16)),
               height: max(1, min(preferredHeight, available.height - 24)))
    }

    public static func clampedFrame(_ frame: CGRect, to visible: CGRect) -> CGRect {
        let width = min(frame.width, visible.width)
        let height = min(frame.height, visible.height)
        return CGRect(x: min(max(frame.minX, visible.minX), visible.maxX - width),
                      y: min(max(frame.minY, visible.minY), visible.maxY - height),
                      width: width, height: height)
    }
}
