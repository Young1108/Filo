import AppKit
import Defaults
import SwiftUI

/// Converts vertical scroll-wheel deltas into horizontal scrolling for the
/// card row. Native horizontal trackpad swipes pass through untouched.
///
/// The row must not use `.scrollTargetBehavior(.viewAligned)`: snapping the
/// row to the nearest card after every wheel gesture makes the row jump
/// backwards once scrolling stops.
struct HorizontalScrollWheelBridge: NSViewRepresentable {
  let controller: StackScrollController

  func makeNSView(context: Context) -> NSView {
    BridgeView(controller: controller)
  }

  func updateNSView(_ nsView: NSView, context: Context) {
    // Content width changes do not notify the bridge by themselves. Resolve
    // again after SwiftUI finishes laying out the updated card row.
    DispatchQueue.main.async { [weak nsView] in
      (nsView as? BridgeView)?.refresh()
    }
  }
}

private final class BridgeView: NSView {
  private let controller: StackScrollController
  private var monitor: Any?
  private weak var resolvedScrollView: NSScrollView?
  private weak var observedWindow: NSWindow?

  init(controller: StackScrollController) {
    self.controller = controller
    super.init(frame: .zero)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()

    if window == nil {
      removeMonitor()
      removeWindowObserver()
      controller.detach()
    } else {
      installMonitor()
      installWindowObserver()
      DispatchQueue.main.async { [weak self] in
        self?.refresh()
      }
    }
  }

  // `monitor` is non-Sendable, so cleanup must run on the view's actor.
  isolated deinit {
    removeMonitor()
    removeWindowObserver()
  }

  func refresh() {
    guard window != nil else { return }
    _ = resolveScrollView()
  }

  /// Resolved lazily because the SwiftUI scroll view is not necessarily an
  /// ancestor when the bridge is first attached.
  private func resolveScrollView() -> NSScrollView? {
    if let cached = resolvedScrollView, cached.window === window {
      controller.attach(cached)
      return cached
    }

    resolvedScrollView = nil
    var current: NSView? = superview
    while let view = current {
      if let scrollView = view as? NSScrollView,
         let documentView = scrollView.documentView,
         Self.isCardRowScrollView(scrollView, documentView: documentView) {
        resolvedScrollView = scrollView
        controller.attach(scrollView)
        removeWindowObserver()
        return scrollView
      }
      current = view.superview
    }

    guard let contentView = window?.contentView,
          let scrollView = Self.firstCardRowScrollView(in: contentView) else {
      return nil
    }
    resolvedScrollView = scrollView
    controller.attach(scrollView)
    removeWindowObserver()
    return scrollView
  }

  private static func firstCardRowScrollView(in view: NSView) -> NSScrollView? {
    if let scrollView = view as? NSScrollView,
       let documentView = scrollView.documentView,
       Self.isCardRowScrollView(scrollView, documentView: documentView) {
      return scrollView
    }

    for subview in view.subviews {
      if let found = firstCardRowScrollView(in: subview) {
        return found
      }
    }

    return nil
  }

  private static func isCardRowScrollView(_ scrollView: NSScrollView, documentView: NSView) -> Bool {
    let viewport = scrollView.contentView.bounds
    let matchesRowHeight = abs(viewport.height - StackLayout.cardHeight) < 2
    let exceedsCardWidth = viewport.width > StackLayout.cardWidth * 2
    return (matchesRowHeight && exceedsCardWidth) ||
      documentView.frame.width > viewport.width + 1
  }

  private func installMonitor() {
    guard monitor == nil else { return }

    monitor = NSEvent.addLocalMonitorForEvents(matching: [.scrollWheel]) { [weak self] event in
      guard let self else { return event }
      return self.handleScroll(event) ? nil : event
    }
  }

  private func installWindowObserver() {
    guard observedWindow == nil, let window else { return }
    observedWindow = window
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(windowDidUpdate),
      name: NSWindow.didUpdateNotification,
      object: window
    )
  }

  @objc
  private func windowDidUpdate() {
    guard resolvedScrollView == nil else {
      removeWindowObserver()
      return
    }
    _ = resolveScrollView()
  }

  private func handleScroll(_ event: NSEvent) -> Bool {
    guard Defaults[.layoutMode] == .stack else { return false }
    guard !AppState.shared.isEditingItem else { return false }
    guard let window, let scrollView = resolveScrollView() else { return false }

    let clipView = scrollView.contentView
    guard let documentView = scrollView.documentView,
          documentView.frame.width > clipView.bounds.width + 1 else {
      return false
    }

    guard let location = locationInWindow(event, window: window) else { return false }
    let frameInWindow = scrollView.convert(scrollView.bounds, to: nil)
    guard frameInWindow.contains(location) else { return false }

    let deltaX = event.scrollingDeltaX
    let deltaY = event.scrollingDeltaY
    // Horizontal trackpad swipes and tilt wheels keep AppKit's native path.
    guard abs(deltaY) > abs(deltaX) else { return false }

    let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    let animated = !event.hasPreciseScrollingDeltas && !reduceMotion
    return controller.scroll(byDeltaY: deltaY, precise: event.hasPreciseScrollingDeltas, animated: animated)
  }

  private func locationInWindow(_ event: NSEvent, window: NSWindow) -> NSPoint? {
    if event.window === window ||
        (event.windowNumber > 0 && event.windowNumber == window.windowNumber) {
      return event.locationInWindow
    }

    // Reposted wheel events have no attached window and carry screen
    // coordinates. Supporting them keeps event injection and UI automation
    // compatible with the same handler.
    if event.window == nil || event.windowNumber == 0 {
      return window.convertPoint(fromScreen: event.locationInWindow)
    }

    return nil
  }

  private func removeMonitor() {
    guard let monitor else { return }
    NSEvent.removeMonitor(monitor)
    self.monitor = nil
  }

  private func removeWindowObserver() {
    guard let observedWindow else { return }
    NotificationCenter.default.removeObserver(
      self,
      name: NSWindow.didUpdateNotification,
      object: observedWindow
    )
    self.observedWindow = nil
  }
}
