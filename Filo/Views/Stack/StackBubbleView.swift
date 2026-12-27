import AppKit
import SwiftUI

/// Preview bubble shown above the selected card in the stack layout.
/// It never resizes the window; it is positioned inside the transparent
/// area above the card strip.
struct StackBubbleView: View {
  let item: HistoryItemDecorator
  let cardFrame: CGRect?
  let panelSize: CGSize
  let headerHeight: CGFloat
  let focusRequest: Int

  @State private var bubbleSize: CGSize = .zero

  /// Horizontal center of the card the bubble points at.
  private var anchorX: CGFloat {
    cardFrame?.midX ?? panelSize.width / 2
  }

  /// Top edge of the card strip in panel coordinates.
  private var anchorTop: CGFloat {
    panelSize.height - StackLayout.cardHeight - 2 * StackLayout.stripVerticalPadding - headerHeight
  }

  private var centerX: CGFloat {
    let half = bubbleSize.width / 2
    let minX = StackLayout.bubbleEdgeMargin + half
    let maxX = max(minX, panelSize.width - StackLayout.bubbleEdgeMargin - half)
    return min(max(anchorX, minX), maxX)
  }

  private var centerY: CGFloat {
    max(StackLayout.bubbleEdgeMargin, anchorTop - StackLayout.bubbleGap - bubbleSize.height / 2)
  }

  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    StackBubbleContentView(item: item, focusRequest: focusRequest)
      // The glass backdrop renders light inside the transparent panel even when
      // the app is in dark appearance, so the bubble chrome is pinned to the
      // light scheme to stay readable. Without this the toolbar and the hint
      // row are white-on-light-gray.
      .environment(\.colorScheme, .light)
      .frame(width: StackLayout.bubbleMaxWidth)
      .frame(maxHeight: StackLayout.bubbleMaxHeight)
      .background {
        // Same backdrop as the card strip, so the bubble reads as part of the
        // panel instead of a separate dark box.
        if #available(macOS 26.0, *) {
          GlassEffectView()
        } else {
          VisualEffectView()
        }
      }
      .overlay {
        // A restrained light wash separates the preview surface from the strip
        // without introducing an opaque popover or a composited shadow.
        shape.fill(Color.white.opacity(0.12))
      }
      .clipShape(shape)
      .overlay {
        shape.strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
      }
      // No `.shadow` here on purpose: inside the transparent NSPanel a SwiftUI
      // shadow is composited as a hard dark ring around the view instead of a
      // soft blur, which reads as a hand-drawn black frame.
      .onGeometryChange(for: CGSize.self) { $0.size } action: { bubbleSize = $0 }
      .position(x: centerX, y: centerY)
      .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: bubbleSize)
      .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .bottom)))
      .accessibilityElement(children: .contain)
      .accessibilityIdentifier("stack-preview-bubble")
  }

  private var shape: RoundedRectangle {
    RoundedRectangle(cornerRadius: StackLayout.bubbleCornerRadius, style: .continuous)
  }
}
