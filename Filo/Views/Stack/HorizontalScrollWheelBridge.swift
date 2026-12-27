import AppKit
import Defaults
import SwiftUI

/// Converts vertical scroll-wheel deltas into horizontal scrolling for the
/// card row, so the wheel drives the scrollbar the same way it drives a web
/// page. Native horizontal trackpad swipes pass through untouched.
///
/// The row must not use `.scrollTargetBehavior(.viewAligned)`: that behavior
/// snaps the row back to the nearest card once scrolling stops, which reads as
/// the row jumping backwards after every wheel gesture.
struct HorizontalScrollWheelBridge: NSViewRepresentable {
  func makeNSView(context: Context) -> NSView {
    BridgeView()
  }

  func updateNSView(_ nsView: NSView, context: Context) {}
}

private final class BridgeView: NSView {
  private var monitor: Any?
  private weak var resolvedScrollView: NSScrollView?

  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()

    if window == nil {
      removeMonitor()
    } else {
      installMonitor()
    }
  }

  // `monitor` is non-Sendable, so the cleanup must run on the view's actor.
  isolated deinit {
    removeMonitor()
  }

  /// Resolved lazily on every event: when the bridge is attached, the SwiftUI
  /// scroll view is not necessarily an ancestor yet.
  private func resolveScrollView() -> NSScrollView? {
    if let cached = resolvedScrollView, cached.window === window { return cached }
    var current: NSView? = superview
    while let view = current {
      if let scrollView = view as? NSScrollView {
        return scrollView
      }
      current = view.superview
    }

    guard let contentView = window?.contentView else { return nil }
    resolvedScrollView = Self.firstHorizontallyScrollableScrollView(in: contentView)
    return resolvedScrollView
  }

  private static func firstHorizontallyScrollableScrollView(in view: NSView) -> NSScrollView? {
    if let scrollView = view as? NSScrollView,
       let documentView = scrollView.documentView,
       documentView.frame.width > scrollView.contentView.bounds.width + 1 {
      return scrollView
    }

    for subview in view.subviews {
      if let found = firstHorizontallyScrollableScrollView(in: subview) {
        return found
      }
    }

    return nil
  }

  private func installMonitor() {
    guard monitor == nil else { return }

    monitor = NSEvent.addLocalMonitorForEvents(matching: [.scrollWheel]) { [weak self] event in
      guard let self else { return event }
      guard Defaults[.layoutMode] == .stack else { return event }
      guard !AppState.shared.isEditingItem else { return event }
      guard event.window === self.window else { return event }

      guard let scrollView = self.resolveScrollView() else { return event }

      // Leave the wheel alone outside the card row (e.g. inside the bubble).
      let frameInWindow = scrollView.convert(scrollView.bounds, to: nil)
      guard frameInWindow.contains(event.locationInWindow) else { return event }

      let deltaX = event.scrollingDeltaX
      let deltaY = event.scrollingDeltaY
      // Only remap predominantly vertical wheel movement; horizontal trackpad
      // swipes keep the native scrolling.
      guard abs(deltaY) > abs(deltaX) else { return event }

      // AppKit reports a positive `scrollingDeltaY` when the wheel is rolled
      // down, which scrolls forward through the row (content moves left).
      let scale: CGFloat = event.hasPreciseScrollingDeltas ? 1 : 10
      let clipView = scrollView.contentView
      var origin = clipView.bounds.origin
      origin.x += deltaY * scale
      let maxOrigin = max(0, (scrollView.documentView?.frame.width ?? 0) - clipView.bounds.width)
      origin.x = min(max(origin.x, 0), maxOrigin)

      if event.hasPreciseScrollingDeltas || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
        // Trackpad deltas arrive as a continuous stream; applying them 1:1 is
        // exactly what the native scroller does.
        clipView.scroll(origin)
        scrollView.reflectScrolledClipView(clipView)
      } else {
        // A classic wheel reports whole notches, so each one would otherwise
        // land as a visible jump. Glide instead.
        NSAnimationContext.runAnimationGroup { context in
          context.duration = 0.14
          context.timingFunction = CAMediaTimingFunction(name: .easeOut)
          clipView.animator().setBoundsOrigin(origin)
        }
        scrollView.reflectScrolledClipView(clipView)
      }

      return nil
    }
  }

  private func removeMonitor() {
    guard let monitor else { return }
    NSEvent.removeMonitor(monitor)
    self.monitor = nil
  }
}
