import AppKit
import Defaults
import Foundation

/// Layout used by the popup panel.
enum LayoutMode: String, CaseIterable, Identifiable, CustomStringConvertible, Defaults.Serializable {
  /// Classic vertical list popup.
  case list
  /// Paste-style bottom-docked horizontal card stack.
  case stack

  var id: Self { self }

  var description: String {
    switch self {
    case .list:
      return NSLocalizedString("LayoutModeList", tableName: "AppearanceSettings", comment: "")
    case .stack:
      return NSLocalizedString("LayoutModeStack", tableName: "AppearanceSettings", comment: "")
    }
  }
}

/// Geometry constants for the bottom card stack layout.
enum StackLayout {
  static let cardWidth: CGFloat = 220
  static let cardHeight: CGFloat = 148
  static let cardSpacing: CGFloat = 12
  static let cardCornerRadius: CGFloat = 12
  static let cardContentInset: CGFloat = 10
  static let cardTextLineLimit = 6
  /// Bottom row reserved for the application icon and the copy date.
  static let cardFooterHeight: CGFloat = 32
  static let cardAppIconSize: CGFloat = 18

  static let stripVerticalPadding: CGFloat = 12
  static let stripHorizontalPadding: CGFloat = 16
  static let stripCornerRadius: CGFloat = 16
  static let headerRowHeight: CGFloat = 24
  static let headerToCardsSpacing: CGFloat = 8
  static let searchMaxWidth: CGFloat = 360
  static let scrollIndicatorThickness: CGFloat = 6
  static let scrollIndicatorMinThumbWidth: CGFloat = 48
  /// A coarse mouse-wheel notch reports a small line delta. Scale it enough to
  /// make the horizontal row respond visibly without skipping whole cards.
  static let wheelPointsPerLine: CGFloat = 32

  static let bubbleMaxWidth: CGFloat = 460
  static let bubbleMaxHeight: CGFloat = 300
  static let bubbleGap: CGFloat = 10
  static let bubbleEdgeMargin: CGFloat = 12
  static let bubbleArrowSize: CGFloat = 12
  static let bubbleCornerRadius: CGFloat = 14

  static let windowWidthFraction: CGFloat = 0.8
  static let windowMinWidth: CGFloat = 720
  static let windowMaxWidth: CGFloat = 1600
  /// Gap below the docked strip, so its rounded bottom corners are not flush
  /// with the screen edge.
  static let dockBottomMargin: CGFloat = 12

  static var stripHeight: CGFloat {
    stripVerticalPadding * 2 + headerRowHeight + headerToCardsSpacing + cardHeight
  }

  static func panelWidth(for screen: NSScreen?) -> CGFloat {
    let screenWidth = screen?.visibleFrame.width ?? 1280
    return min(max(screenWidth * windowWidthFraction, windowMinWidth), windowMaxWidth).rounded()
  }

  /// Total window height: transparent bubble area above the visible strip.
  static func panelHeight() -> CGFloat {
    stripHeight + bubbleGap + bubbleMaxHeight + bubbleEdgeMargin
  }

  static func panelSize(for screen: NSScreen?) -> NSSize {
    NSSize(width: panelWidth(for: screen), height: panelHeight())
  }

  /// Origin of the stack panel: horizontally centred on the bottom edge of the
  /// visible frame.
  ///
  /// The stack layout is a bottom dock, so the configured popup position
  /// (status item, cursor, frontmost window) is deliberately ignored. A panel
  /// this wide anchored to the status item gets clamped flush against the right
  /// edge of the screen, which leaves the card row off-centre and the last
  /// cards clipped.
  static func panelOrigin(for screen: NSScreen?, size: NSSize) -> NSPoint {
    guard let frame = screen?.visibleFrame else { return .zero }

    let x = min(max(frame.midX - size.width / 2, frame.minX), max(frame.minX, frame.maxX - size.width))
    return NSPoint(x: x, y: frame.minY + dockBottomMargin)
  }
}
