import AppKit
import SwiftUI

/// Position of the horizontal card row, shared by the wheel bridge and the
/// slim scroll indicator in the strip's bottom padding.
nonisolated struct StackScrollMetrics: Equatable, Sendable {
  var viewportWidth: CGFloat = 0
  var contentWidth: CGFloat = 0
  var offsetX: CGFloat = 0

  var maxOffsetX: CGFloat {
    max(0, contentWidth - viewportWidth)
  }

  var isScrollable: Bool {
    maxOffsetX > 0.5
  }

  var progress: CGFloat {
    guard maxOffsetX > 0 else { return 0 }
    return min(max(offsetX / maxOffsetX, 0), 1)
  }
}

/// Keeps the SwiftUI scroll indicator in sync with the underlying AppKit
/// scroll view, including native trackpad swipes and keyboard-driven scrolls.
@MainActor
final class StackScrollController: ObservableObject {
  @Published private(set) var metrics = StackScrollMetrics()

  private weak var scrollView: NSScrollView?
  private var observedViews: [NSView] = []
  private var metricsRefreshScheduled = false

  func attach(_ scrollView: NSScrollView) {
    guard self.scrollView !== scrollView else {
      scheduleMetricsRefresh()
      return
    }

    detach()
    guard let documentView = scrollView.documentView else { return }

    self.scrollView = scrollView
    let clipView = scrollView.contentView
    observedViews = [clipView, documentView]
    clipView.postsBoundsChangedNotifications = true
    clipView.postsFrameChangedNotifications = true
    documentView.postsFrameChangedNotifications = true

    let center = NotificationCenter.default
    for view in observedViews {
      center.addObserver(
        self,
        selector: #selector(viewGeometryDidChange),
        name: NSView.boundsDidChangeNotification,
        object: view
      )
      center.addObserver(
        self,
        selector: #selector(viewGeometryDidChange),
        name: NSView.frameDidChangeNotification,
        object: view
      )
    }

    scheduleMetricsRefresh()
  }

  func detach() {
    let center = NotificationCenter.default
    for view in observedViews {
      center.removeObserver(self, name: NSView.boundsDidChangeNotification, object: view)
      center.removeObserver(self, name: NSView.frameDidChangeNotification, object: view)
    }
    observedViews = []
    scrollView = nil
    scheduleMetricsRefresh()
  }

  @objc
  private func viewGeometryDidChange() {
    scheduleMetricsRefresh()
  }

  /// AppKit posts layout notifications while SwiftUI may still be updating its
  /// view tree. Coalesce those publishes to the next run-loop turn.
  private func scheduleMetricsRefresh() {
    guard !metricsRefreshScheduled else { return }
    metricsRefreshScheduled = true
    DispatchQueue.main.async { [weak self] in
      guard let self else { return }
      metricsRefreshScheduled = false
      refreshMetrics()
    }
  }

  func refreshMetrics() {
    guard let scrollView, let documentView = scrollView.documentView else {
      if metrics != StackScrollMetrics() {
        metrics = StackScrollMetrics()
      }
      return
    }

    let clipView = scrollView.contentView
    let next = StackScrollMetrics(
      viewportWidth: clipView.bounds.width,
      contentWidth: documentView.frame.width,
      offsetX: clipView.bounds.origin.x
    )
    guard next != metrics else { return }
    metrics = next
  }

  /// Advances the row by a vertical wheel delta. Precise deltas are already in
  /// points; coarse wheel lines are scaled to a readable distance on the row.
  @discardableResult
  func scroll(byDeltaY deltaY: CGFloat, precise: Bool, animated: Bool) -> Bool {
    guard let scrollView, let documentView = scrollView.documentView else { return false }

    let clipView = scrollView.contentView
    let maxOffsetX = max(0, documentView.frame.width - clipView.bounds.width)
    guard maxOffsetX > 0.5 else { return false }

    let scale = precise ? 1 : StackLayout.wheelPointsPerLine
    let targetX = min(max(clipView.bounds.origin.x + deltaY * scale, 0), maxOffsetX)
    var origin = clipView.bounds.origin
    origin.x = targetX

    if animated {
      NSAnimationContext.runAnimationGroup { context in
        context.duration = 0.14
        context.timingFunction = CAMediaTimingFunction(name: .easeOut)
        clipView.animator().setBoundsOrigin(origin)
      }
    } else {
      clipView.scroll(to: origin)
    }
    scrollView.reflectScrolledClipView(clipView)
    refreshMetrics()
    return true
  }

  func scroll(toProgress progress: CGFloat) {
    guard let scrollView, let documentView = scrollView.documentView else { return }

    let clipView = scrollView.contentView
    let maxOffsetX = max(0, documentView.frame.width - clipView.bounds.width)
    var origin = clipView.bounds.origin
    origin.x = min(max(progress, 0), 1) * maxOffsetX
    clipView.scroll(to: origin)
    scrollView.reflectScrolledClipView(clipView)
    refreshMetrics()
  }

  func step(by progressDelta: CGFloat) {
    scroll(toProgress: metrics.progress + progressDelta)
  }
}

/// A low-contrast native-feeling scrubber that lives in the strip's existing
/// bottom padding, so showing it never changes the strip height.
struct StackScrollIndicator: View {
  @ObservedObject var controller: StackScrollController
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.colorScheme) private var colorScheme
  @State private var isHovering = false
  @State private var dragGrabOffset: CGFloat?

  var body: some View {
    if controller.metrics.isScrollable {
      GeometryReader { proxy in
        let trackWidth = max(proxy.size.width, 1)
        let metrics = controller.metrics
        let ratio = min(max(metrics.viewportWidth / max(metrics.contentWidth, 1), 0), 1)
        let thumbWidth = min(trackWidth, max(StackLayout.scrollIndicatorMinThumbWidth, trackWidth * ratio))
        let travel = max(0, trackWidth - thumbWidth)
        let thumbX = travel * metrics.progress
        let active = isHovering || dragGrabOffset != nil
        let trackColor = colorScheme == .dark
          ? Color.white.opacity(active ? 0.20 : 0.14)
          : Color.black.opacity(active ? 0.18 : 0.12)
        let thumbColor = colorScheme == .dark
          ? Color.white.opacity(active ? 0.86 : 0.72)
          : Color.black.opacity(active ? 0.80 : 0.64)

        ZStack(alignment: .leading) {
          Capsule()
            .fill(trackColor)

          Capsule()
            .fill(thumbColor)
            .frame(width: thumbWidth)
            .offset(x: thumbX)
        }
        .frame(height: StackLayout.scrollIndicatorThickness)
        .frame(maxHeight: .infinity)
        .contentShape(Rectangle())
        .gesture(dragGesture(thumbWidth: thumbWidth, travel: travel))
        .onHover { hovering in
          withAnimation(reduceMotion ? nil : .easeOut(duration: 0.12)) {
            isHovering = hovering
          }
        }
      }
      .frame(height: 12)
      .accessibilityElement()
      .accessibilityLabel(Text("stack_scroll_indicator_accessibility_label"))
      .accessibilityValue(Text(verbatim: "\(Int((controller.metrics.progress * 100).rounded()))%"))
      .accessibilityAdjustableAction { direction in
        switch direction {
        case .increment:
          controller.step(by: 0.1)
        case .decrement:
          controller.step(by: -0.1)
        @unknown default:
          break
        }
      }
      .transition(.opacity)
    }
  }

  private func dragGesture(thumbWidth: CGFloat, travel: CGFloat) -> some Gesture {
    DragGesture(minimumDistance: 0)
      .onChanged { value in
        let grabOffset: CGFloat
        if let dragGrabOffset {
          grabOffset = dragGrabOffset
        } else {
          let initialThumbX = travel * controller.metrics.progress
          if value.startLocation.x >= initialThumbX,
             value.startLocation.x <= initialThumbX + thumbWidth {
            grabOffset = value.startLocation.x - initialThumbX
          } else {
            grabOffset = thumbWidth / 2
          }
          dragGrabOffset = grabOffset
        }

        guard travel > 0 else { return }
        let targetX = min(max(value.location.x - grabOffset, 0), travel)
        controller.scroll(toProgress: targetX / travel)
      }
      .onEnded { _ in
        dragGrabOffset = nil
      }
  }
}
