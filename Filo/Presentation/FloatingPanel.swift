import Defaults
import SwiftUI

// An NSPanel subclass that implements floating panel traits.
// https://stackoverflow.com/questions/46023769/how-to-show-a-window-without-stealing-focus-on-macos
class FloatingPanel<Content: View>: NSPanel, NSWindowDelegate {
  var isPresented: Bool = false
  private var cursorBounds: NSRect?
  private var cursorLimit: CGFloat?
  var statusBarButton: NSStatusBarButton?
  let onClose: () -> Void

  override var isMovable: Bool {
    get { Defaults[.popupPosition] != .statusItem && Defaults[.popupPosition] != .bottom }
    set {}
  }

  init(
    contentRect: NSRect,
    identifier: String = "",
    statusBarButton: NSStatusBarButton? = nil,
    onClose: @escaping () -> Void,
    view: () -> Content
  ) {
    self.onClose = onClose

    super.init(
        contentRect: contentRect,
        styleMask: [.nonactivatingPanel, .resizable, .closable, .fullSizeContentView],
        backing: .buffered,
        defer: false
    )

    self.statusBarButton = statusBarButton
    self.identifier = NSUserInterfaceItemIdentifier(identifier)

    Defaults[.windowSize] = contentRect.size
    delegate = self

    animationBehavior = .none
    isFloatingPanel = true
    // TODO: Automatically detect Chrome autofill that uses window layer 999 and set to screenSaver (1000). See #1403.
    level = .statusBar
    collectionBehavior = [.auxiliary, .stationary, .moveToActiveSpace, .fullScreenAuxiliary]
    titleVisibility = .hidden
    titlebarAppearsTransparent = true
    isMovableByWindowBackground = true
    hidesOnDeactivate = false
    backgroundColor = .clear
    titlebarSeparatorStyle = .none

    // Hide all traffic light buttons
    standardWindowButton(.closeButton)?.isHidden = true
    standardWindowButton(.miniaturizeButton)?.isHidden = true
    standardWindowButton(.zoomButton)?.isHidden = true

    contentView = NSHostingView(
      rootView: FloatingPanelRootView(
        content: view(),
        onWindowDragEnded: { [weak self] in
          self?.saveWindowPosition()
        }
      )
    )
    applyRoundedCorners()
  }

  private func applyRoundedCorners() {
    let radius = Popup.cornerRadius + Popup.horizontalPadding

    for view in [contentView, contentView?.superview].compactMap({ $0 }) {
      view.wantsLayer = true
      view.layer?.cornerRadius = radius
      view.layer?.cornerCurve = .continuous
      view.layer?.masksToBounds = true
    }
  }

  func focusSearchField() {
    guard !AppState.shared.isEditingItem, attachedSheet == nil, let contentView else { return }
    func searchField(in view: NSView) -> NSTextField? {
      if let field = view as? NSTextField, field.isEditable { return field }
      for child in view.subviews {
        if let field = searchField(in: child) { return field }
      }
      return nil
    }
    if let field = searchField(in: contentView), field.currentEditor() == nil {
      makeFirstResponder(field)
    }
  }

  func toggle(height: CGFloat, at popupPosition: PopupPosition = Defaults[.popupPosition]) {
    if isPresented {
      close()
    } else {
      open(height: height, at: popupPosition)
    }
  }

  func open(height: CGFloat, at popupPosition: PopupPosition = Defaults[.popupPosition]) {
    cursorBounds = nil
    cursorLimit = nil
    if AppState.shared.isStackLayout {
      let screen = NSScreen.forPopup
      let size = StackLayout.panelSize(for: screen)
      styleMask = [.nonactivatingPanel, .closable, .fullSizeContentView]
      isMovableByWindowBackground = false
      setContentSize(size)
      // Always docked bottom-centre; `popupPosition` only applies to the list
      // layout (see `StackLayout.panelOrigin`).
      setFrameOrigin(StackLayout.panelOrigin(for: screen, size: size))
      orderFrontRegardless()
      makeKey()
      isPresented = true
      return
    }

    styleMask = [.nonactivatingPanel, .resizable, .closable, .fullSizeContentView]
    isMovableByWindowBackground = true

    let size = Defaults[.windowSize]
    let minimumHeight: CGFloat = AppState.shared.popup.minimumHeight
    if popupPosition == .cursor {
      let mouse = NSEvent.mouseLocation
      cursorBounds = NSScreen.screens.first { $0.frame.contains(mouse) }?.visibleFrame
      if let bounds = cursorBounds {
        cursorLimit = PopupPosition.cursorHeight(at: mouse, visibleFrame: bounds, minimum: minimumHeight)
      }
    }
    let finalWidth = min(size.width, cursorBounds?.width ?? size.width)
    let finalHeight = min(max(min(height, size.height), minimumHeight), cursorLimit ?? size.height)
    setContentSize(NSSize(width: finalWidth, height: finalHeight))
    setFrameOrigin(popupPosition.origin(size: frame.size, statusBarButton: statusBarButton))
    orderFrontRegardless()
    makeKey()
    isPresented = true

    if popupPosition == .statusItem {
      DispatchQueue.main.async {
        self.statusBarButton?.isHighlighted = true
      }
    }
  }

  // 预览开合也沿用呼出时的可用范围，避免鼠标移动后列表跟着跳动。
  func constrainedListFrame(_ proposed: NSRect) -> NSRect {
    guard let bounds = cursorBounds, let limit = cursorLimit else { return proposed }
    let width = min(bounds.width, proposed.width)
    let height = min(limit, proposed.height)
    return NSRect(x: max(bounds.minX, min(proposed.minX, bounds.maxX - width)),
                  y: max(bounds.minY, min(proposed.maxY - height, bounds.maxY - height)),
                  width: width, height: height)
  }

  func verticallyResize(to newHeight: CGFloat) {
    // Stack layout has a fixed height; never resize it from content.
    guard !AppState.shared.isStackLayout else { return }

    var newSize = frame.size
    newSize.height = min(newHeight, cursorLimit ?? newHeight)
    var newOrigin = frame.origin
    // Bottom-docked panel keeps its bottom edge fixed and grows upward.
    if Defaults[.popupPosition] != .bottom {
      newOrigin.y += (frame.height - newSize.height)
    }

    let target = constrainedListFrame(NSRect(origin: newOrigin, size: newSize))
    NSAnimationContext.runAnimationGroup { (context) in
      context.duration = 0.2
      animator().setFrame(target, display: true)
    }
  }

  func determinePreviewPlacement() {
    guard !AppState.shared.isStackLayout else { return }
    let preview = AppState.shared.preview
    guard !preview.state.isOpen else { return }
    let newSize = preview.computeSizeWithPreview(frame.size, state: .open)
    preview.placement = preview.computePlacement(window: self, for: newSize)
  }

  func saveWindowPosition() {
    guard !AppState.shared.isStackLayout else { return }
    if let screenFrame = screen?.visibleFrame {
      // Only store the size of the window without the preview
      let width = AppState.shared.preview.contentWidth

      let anchorX = frame.minX + width / 2 - screenFrame.minX
      let anchorY = frame.maxY - screenFrame.minY
      Defaults[.windowPosition] = NSPoint(x: anchorX / screenFrame.width, y: anchorY / screenFrame.height)
    }
  }

  func saveWindowFrame(frame: NSRect) {
    Defaults[.windowSize] = frame.size
    saveWindowPosition()
  }

  func windowWillResize(_ sender: NSWindow, to frameSize: NSSize) -> NSSize {
    // Stack layout geometry is fixed and must never leak into list-mode defaults.
    guard !AppState.shared.isStackLayout else { return frame.size }

    let preview = AppState.shared.preview

    if inLiveResize {
      cursorBounds = nil
      cursorLimit = nil
    }
    if inLiveResize && preview.resizingMode == .none {
      let screenPoint = NSEvent.mouseLocation
      let windowPoint = convertPoint(fromScreen: screenPoint)
      let location: SlideoutPlacement = windowPoint.x <= frame.width / 2 ? .left : .right
      if (location == preview.placement) && preview.state == .open {
        preview.startResize(mode: .slideout)
      } else {
        preview.startResize(mode: .content)
      }
    }

    var finalFrameSize = frameSize
    var minContent = preview.minimumContentWidth
    var minPreview = 0.0

    if inLiveResize && preview.resizingMode != .none {
      if preview.resizingMode == .content && preview.state == .open {
        minPreview = preview.slideoutWidth
      }
      if preview.resizingMode == .slideout {
        minPreview = preview.minimumSlideoutWidth
        minContent = preview.contentWidth
      }
    }
    finalFrameSize.width = max(finalFrameSize.width, minContent + minPreview)

    if !AppState.shared.preview.state.isAnimating {
      var size = frame.size
      // Only store the size of the window without the preview
      size.width = AppState.shared.preview.contentWidth
      saveWindowFrame(frame: NSRect(origin: frame.origin, size: size))
    }

    let minimumHeight = AppState.shared.popup.minimumHeight
    finalFrameSize.height = max(finalFrameSize.height, minimumHeight)

    return finalFrameSize
  }

  func windowWillMove(_ notification: Notification) {
    cursorBounds = nil
    cursorLimit = nil
    determinePreviewPlacement()
  }

  func windowDidMove(_ notification: Notification) {
    determinePreviewPlacement()
  }

  func windowWillStartLiveResize(_ notification: Notification) {
    AppState.shared.cancelPreviewAutoOpen()
  }

  func windowDidEndLiveResize(_ notification: Notification) {
    guard !AppState.shared.isStackLayout else { return }
    AppState.shared.preview.startAutoOpen()
    AppState.shared.preview.endResize()
  }

  func windowDidBecomeKey(_ notification: Notification) {
    Task { @MainActor [weak self] in
      guard let self, isKeyWindow, firstResponder === self else { return }
      contentView?.layoutSubtreeIfNeeded()
      focusSearchField()
    }
    AppState.shared.enablePreviewAutoOpen()

    if AppState.shared.navigator.leadHistoryItem != nil {
      AppState.shared.startPreviewAutoOpen()
    }
  }

  func windowDidResignKey(_ notification: Notification) {
    AppState.shared.disablePreviewAutoOpen()
  }

  // Close automatically when out of focus, e.g. outside click.
  override func resignKey() {
    super.resignKey()
    // Don't hide while a modal interaction from this panel is active.
    if NSApp.alertWindow == nil && !AppState.shared.suppressPopupAutoClose {
      close()
    }
  }

  override func close() {
    super.close()
    let appState = AppState.shared
    appState.preview.state = .closed
    appState.bubblePreview.close()
    appState.isEditingItem = false
    appState.navigator.isDragAndDropInProgress = false
    appState.navigator.isManualMultiSelect = false
    isPresented = false
    statusBarButton?.isHighlighted = false
    onClose()
  }

  // Allow text inputs inside the panel can receive focus
  override var canBecomeKey: Bool {
    return true
  }
}

private struct FloatingPanelRootView<Content: View>: View {
  @State private var appState = AppState.shared

  let content: Content
  let onWindowDragEnded: () -> Void

  var body: some View {
    content
      // The safe area is ignored because the title bar still interferes with the geometry
      .ignoresSafeArea()
      .gesture(
        DragGesture()
          .onEnded { _ in
            onWindowDragEnded()
          }
      )
  }
}
