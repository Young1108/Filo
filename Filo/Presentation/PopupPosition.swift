import AppKit.NSEvent
import Defaults
import Foundation

enum PopupPosition: String, CaseIterable, Identifiable, CustomStringConvertible, Defaults.Serializable {
  case cursor
  case statusItem
  case window
  case center
  case lastPosition
  case bottom

  var id: Self { self }

  var description: String {
    switch self {
    case .cursor:
      return NSLocalizedString("PopupAtCursor", tableName: "AppearanceSettings", comment: "")
    case .statusItem:
      return NSLocalizedString("PopupAtMenuBarIcon", tableName: "AppearanceSettings", comment: "")
    case .window:
      return NSLocalizedString("PopupAtWindowCenter", tableName: "AppearanceSettings", comment: "")
    case .center:
      return NSLocalizedString("PopupAtScreenCenter", tableName: "AppearanceSettings", comment: "")
    case .lastPosition:
      return NSLocalizedString("PopupAtLastPosition", tableName: "AppearanceSettings", comment: "")
    case .bottom:
      return NSLocalizedString("PopupAtScreenBottom", tableName: "AppearanceSettings", comment: "")
    }
  }

  func origin(size: NSSize, statusBarButton: NSStatusBarButton?) -> NSPoint {
    switch self {
    case .center:
      if let frame = NSScreen.forPopup?.visibleFrame {
        return NSRect.centered(ofSize: size, in: frame).origin
      }
    case .window:
      if let frame = NSWorkspace.shared.frontmostApplication?.windowFrame {
        return NSRect.centered(ofSize: size, in: frame).origin
      }
    case .statusItem:
      if let statusBarButton {
        let rectInWindow = statusBarButton.convert(statusBarButton.bounds, to: nil)
        if let screenRect = statusBarButton.window?.convertToScreen(rectInWindow) {
          let topLeftPoint = NSPoint(x: screenRect.minX, y: screenRect.minY - size.height)
          let screen = statusBarButton.window?.screen ?? NSScreen.main
          return constrained(topLeftPoint, ofSize: size, to: screen)
        }
      }
    case .lastPosition:
      if let frame = NSScreen.forPopup?.visibleFrame {
        let relativePos = Defaults[.windowPosition]
        let anchorX = frame.minX + frame.width * relativePos.x
        let anchorY = frame.minY + frame.height * relativePos.y
        // Anchor is top middle of frame
        return NSPoint(x: anchorX - size.width / 2, y: anchorY - size.height)
      }
    case .bottom:
      // Docked to the bottom edge of the visible frame (Paste-style stack):
      // horizontally centered, bottom edge flush with the dock area.
      if let frame = NSScreen.forPopup?.visibleFrame {
        return NSPoint(x: frame.midX - size.width / 2, y: frame.minY)
      }
    default:
      break
    }

    let mouseLocation = NSEvent.mouseLocation
    let screen = NSScreen.screens.first { NSMouseInRect(mouseLocation, $0.frame, false) }
    return Self.cursorOrigin(at: mouseLocation, size: size, visibleFrame: screen?.visibleFrame)
  }

  static func cursorHeight(at point: NSPoint, visibleFrame frame: NSRect, minimum: CGFloat) -> CGFloat {
    let room = max(point.y - frame.minY, frame.maxY - point.y) - 8
    return min(frame.height, max(minimum, room))
  }

  // 优先右下方，空间不足时向左或向上展开。所有坐标均为全局屏幕坐标。
  static func cursorOrigin(at mouse: NSPoint, size: NSSize, visibleFrame: NSRect?) -> NSPoint {
    let gap: CGFloat = 8
    let right = mouse.x + gap
    let below = mouse.y - gap - size.height
    guard let bounds = visibleFrame else { return NSPoint(x: right, y: below) }
    let left = mouse.x - gap - size.width
    let above = mouse.y + gap
    let x = right + size.width <= bounds.maxX || left < bounds.minX ? right : left
    let y = below >= bounds.minY || above + size.height > bounds.maxY ? below : above
    return NSPoint(x: max(bounds.minX, min(x, bounds.maxX - size.width)),
                   y: max(bounds.minY, min(y, bounds.maxY - size.height)))
  }

  // Ensure that window doesn't spill over to an adjacent screen.
  private func constrained(_ origin: NSPoint, ofSize size: NSSize, to screen: NSScreen?) -> NSPoint {
    guard let frame = screen?.visibleFrame else {
      return origin
    }

    return NSPoint(
      x: min(max(origin.x, frame.minX), frame.maxX - size.width),
      y: min(max(origin.y, frame.minY), frame.maxY - size.height)
    )
  }
}
