import Foundation

enum PopupPlacement {
    static func frame(contentSize: CGSize, button: CGRect, visibleFrame: CGRect) -> CGRect {
        let width = min(contentSize.width, visibleFrame.width)
        let height = min(contentSize.height, visibleFrame.height)
        let x = min(max(button.midX - width / 2, visibleFrame.minX), visibleFrame.maxX - width)
        let y = min(max(button.minY - height - 5, visibleFrame.minY), visibleFrame.maxY - height)
        return CGRect(x: x, y: y, width: width, height: height)
    }

    /// Covers the item's full menu bar height; the pointer at the screen's top edge reports `maxY`.
    static func statusItemContains(_ point: CGPoint, item: CGRect, screen: CGRect) -> Bool {
        point.x >= item.minX && point.x < item.maxX && point.y >= item.minY && point.y <= screen.maxY
    }
}
