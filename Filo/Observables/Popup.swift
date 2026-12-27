import Carbon.HIToolbox
import AppKit.NSRunningApplication
import Defaults
import KeyboardShortcuts
import Observation

enum PopupState {
  // Default; shortcut will toggle the popup
  case toggle
  // In this mode, every additional press of the main key
  // will cycle to the next item in the paste history list.
  // Releasing the modifier keys will accept selection and close the popup
  case cycle
  // Transition state when the shortcut is first pressed and
  // we don't know whether we are in "toggle" or "cycle" mode.
  case opening
}

@Observable
class Popup {
  static let verticalSeparatorPadding = 6.0
  static let horizontalSeparatorPadding = 6.0
  static let verticalPadding: CGFloat = 5
  static let horizontalPadding: CGFloat = 5
  static let minimumPreviewHeight: CGFloat = 150

  // Radius used for items inset by the padding. Ensures they visually have the same curvature
  // as the menu.
  static let cornerRadius: CGFloat = if #available(macOS 26.0, *) {
    7
  } else {
    4
  }

  static let itemHeight: CGFloat = if #available(macOS 26.0, *) {
    24
  } else {
    22
  }

  var search = StackSearchState()
  var searchRequested = false
  var needsResize = false
  var height: CGFloat = 0
  var headerHeight: CGFloat = 0
  var extraTopHeight: CGFloat = 0
  var extraBottomHeight: CGFloat = 0
  var footerHeight: CGFloat = 0

  var minimumHeight: CGFloat {
    // Reserve space for 3 items
    return suitableHeight(for: 3 * Popup.itemHeight)
  }

  private var eventsMonitor: Any?

  private var state: PopupState = .toggle

  init() {
    KeyboardShortcuts.onKeyDown(for: .popup, action: handleFirstKeyDown)
    initEventsMonitor()
  }

  isolated deinit {
      deinitEventsMonitor()
  }

  func initEventsMonitor() {
    guard eventsMonitor == nil else { return }

    self.eventsMonitor = NSEvent.addLocalMonitorForEvents(
      matching: [.flagsChanged, .keyDown],
      handler: handleEvent
    )
  }

  func deinitEventsMonitor() {
    guard let eventsMonitor else { return }

    NSEvent.removeMonitor(eventsMonitor)
    self.eventsMonitor = nil
  }

  func open(height: CGFloat, at popupPosition: PopupPosition = Defaults[.popupPosition]) {
    if AppState.shared.isStackLayout {
      AppState.shared.appDelegate?.panel.open(height: StackLayout.panelHeight(), at: popupPosition)
      return
    }
    AppState.shared.appDelegate?.panel.open(height: height, at: popupPosition)
  }

  func reset() {
    search.composing = false
    searchRequested = false
    state = .toggle
    KeyboardShortcuts.enable(.popup)
    // Escape closes the panel without necessarily selecting an item. Leaving
    // the query behind means the next open filters out newly copied content,
    // which looks like clipboard syncing has stopped. Always start fresh.
    AppState.shared.history.searchQuery = ""
  }

  func close() {
    AppState.shared.appDelegate?.panel.close()  // close() calls reset
  }

  func isClosed() -> Bool {
    AppState.shared.appDelegate?.panel.isPresented != true
  }

  func preferredHeight(for newHeight: CGFloat) -> CGFloat {
    var height = newHeight

    var minHeight = self.minimumHeight
    // If the preview is non-empty make sure the window accommodates for it to be visible.
    if AppState.shared.preview.state.isOpen && AppState.shared.navigator.leadSelection != nil {
      minHeight = max(minHeight, Self.minimumPreviewHeight)
    }
    minHeight = max(headerHeight + Self.verticalPadding, minHeight)

    height = max(height, minHeight)
    height = min(height, Defaults[.windowSize].height)
    return height
  }

  private func suitableHeight(for historyListHeight: CGFloat) -> CGFloat {
    return historyListHeight + headerHeight + extraTopHeight + extraBottomHeight + footerHeight
  }

  func resize(height: CGFloat) {
    // The stack layout uses a fixed panel height; content never drives it.
    guard !AppState.shared.isStackLayout else {
      needsResize = false
      return
    }

    self.height = suitableHeight(for: height)
    AppState.shared.appDelegate?.panel.verticallyResize(to: preferredHeight(for: self.height))
    needsResize = false
  }

  private func handleFirstKeyDown() {
    guard !AppState.shared.isEditingItem else { return }

    if isClosed() {
      open(height: height)
      state = .opening
      KeyboardShortcuts.disable(.popup)  // Handle events via eventsMonitor. Re-enable on popup close
      return
    }

    // Filo was not opened via shortcut. We assume toggle mode and close it
    close()
  }

  private func handleEvent(_ event: NSEvent) -> NSEvent? {
    guard !AppState.shared.isEditingItem else { return event }

    switch event.type {
    case .keyDown:
      return handleKeyDown(event)
    case .flagsChanged:
      return handleFlagsChanged(event)
    default:
      return event
    }
  }

  func dismissStackLayer() {
    let state = AppState.shared
    if state.bubblePreview.state.isOpen {
      state.bubblePreview.close()
    } else if searchRequested || !state.history.searchQuery.isEmpty {
      searchRequested = false
      state.history.searchQuery = ""
    } else {
      close()
    }
  }

  private func handleKeyDown(_ event: NSEvent) -> NSEvent? {
    if let panel = AppState.shared.appDelegate?.panel, panel.isPresented, event.window === panel,
       (panel.firstResponder as? NSTextInputClient)?.hasMarkedText() != true {
      if let index = KeyShortcut.numberIndex(for: event),
         NSApp.characterPickerWindow == nil, let item = History.shared.numberedItem(at: index) {
        AppState.shared.navigator.select(item: item)
        History.shared.select(item, flags: HistoryItemAction.paste.modifierFlags)
        return nil
      }
      if panel.firstResponder === panel && event.modifierFlags.isDisjoint(with: [.command, .control]) {
        panel.focusSearchField()
      }
      if event.modifierFlags.intersection([.command, .control, .option, .shift]) == .command,
         event.charactersIgnoringModifiers?.lowercased() == "f" {
        searchRequested = true
        panel.focusSearchField()
        return nil
      }
      if searchRequested && !AppState.shared.isStackLayout && event.keyCode == kVK_Escape {
        searchRequested = false
        History.shared.searchQuery = ""
        return nil
      }
    }
    // 搜索框没有输入时才把退格当作删除历史。标记文本与编辑器优先。
    if !isClosed(), event.window === AppState.shared.appDelegate?.panel,
       event.keyCode == kVK_Delete, !event.isARepeat,
       event.modifierFlags.intersection([.command, .control, .option, .shift, .function]).isEmpty,
       !searchRequested, History.shared.searchQuery.isEmpty,
       (event.window?.firstResponder as? NSTextView)?.string.isEmpty != false,
       (event.window?.firstResponder as? NSTextInputClient)?.hasMarkedText() != true,
       NSApp.characterPickerWindow == nil, AppState.shared.navigator.leadHistoryItem != nil {
      AppState.shared.footer.clearCurrent()
      return nil
    }
    if AppState.shared.isStackLayout, event.window !== AppState.shared.appDelegate?.panel { return event }
    if AppState.shared.isStackLayout, !isClosed(),
       event.keyCode == kVK_Escape, NSApp.characterPickerWindow == nil,
       (NSApp.keyWindow?.firstResponder as? NSTextInputClient)?.hasMarkedText() != true {
      dismissStackLayer()
      return nil
    }

    // In stack layout, arrow keys must work even when the search field has focus,
    // so they are intercepted here before the responder chain consumes them.
    if handleStackArrowKey(event) {
      return nil
    }

    if handleStackEditShortcut(event) {
      return nil
    }

    if handleStackSpaceKey(event) {
      return nil
    }

    if isHotKeyCode(Int(event.keyCode)) {
      if let item = History.shared.pressedShortcutItem {
        AppState.shared.navigator.select(item: item)
        let modifierFlags = NSEvent.ModifierFlags.currentModifierFlags
        Task { @MainActor in
          AppState.shared.history.select(item, flags: modifierFlags)
        }
        return nil
      }

      if state == .opening {
        state = .cycle
        // Next 'if' will highlight next item and then return nil
      }

      if state == .cycle {
        AppState.shared.navigator.highlightNext(allowCycle: true)
        return nil
      }

      if state == .toggle && isHotKeyModifiers(event.modifierFlags) {
        close()
        return nil
      }
    }

    return event
  }

  /// Returns true when the event was consumed as a stack-layout card navigation key.
  private func handleStackArrowKey(_ event: NSEvent) -> Bool {
    guard AppState.shared.isStackLayout else { return false }
    guard !AppState.shared.isEditingItem else { return false }
    guard !isClosed() else { return false }

    // Leave IME composition and the character picker alone.
    if let inputClient = NSApp.keyWindow?.firstResponder as? NSTextInputClient,
       inputClient.hasMarkedText() {
      return false
    }
    guard NSApp.characterPickerWindow == nil else { return false }

    let modifiers = event.modifierFlags
      .intersection(.deviceIndependentFlagsMask)
      .subtracting([.capsLock, .numericPad, .function])
    guard !modifiers.contains(.control) else { return false }

    let isLeft = event.keyCode == kVK_LeftArrow
    let isRight = event.keyCode == kVK_RightArrow
    guard isLeft || isRight else { return false }

    let navigator = AppState.shared.navigator
    if modifiers.contains(.command) || modifiers.contains(.option) {
      if isRight {
        navigator.highlightLast()
      } else {
        navigator.highlightFirst()
      }
    } else {
      if isRight {
        navigator.highlightNext()
      } else {
        navigator.highlightPrevious()
      }
    }
    return true
  }

  /// ⌘E opens the inline editor in the stack bubble.
  private func handleStackEditShortcut(_ event: NSEvent) -> Bool {
    guard AppState.shared.isStackLayout else { return false }
    guard !AppState.shared.isEditingItem else { return false }
    guard !isClosed() else { return false }
    guard AppState.shared.navigator.leadHistoryItem != nil else { return false }

    let modifiers = event.modifierFlags
      .intersection(.deviceIndependentFlagsMask)
      .subtracting([.capsLock, .numericPad, .function])
    guard modifiers == [.command] else { return false }

    guard event.keyCode == kVK_ANSI_E else { return false }

    NotificationCenter.default.post(name: .stackRequestEditItem, object: nil)
    return true
  }

  /// Space toggles the preview bubble of the selected card.
  /// 搜索时空格属于查询，Control-Space 仍可切换预览。
  private func handleStackSpaceKey(_ event: NSEvent) -> Bool {
    guard AppState.shared.isStackLayout else { return false }
    guard !AppState.shared.isEditingItem else { return false }
    guard !isClosed() else { return false }
    guard AppState.shared.navigator.leadHistoryItem != nil else { return false }

    // Leave IME composition and the character picker alone.
    if let inputClient = NSApp.keyWindow?.firstResponder as? NSTextInputClient,
       inputClient.hasMarkedText() {
      return false
    }
    guard NSApp.characterPickerWindow == nil else { return false }

    let modifiers = event.modifierFlags
      .intersection(.deviceIndependentFlagsMask)
      .subtracting([.capsLock, .numericPad, .function])
    guard modifiers.isEmpty else { return false }

    guard !searchRequested, History.shared.searchQuery.isEmpty else { return false }
    guard event.keyCode == kVK_Space else { return false }

    NotificationCenter.default.post(name: .stackTogglePreview, object: nil)
    return true
  }

  private func handleFlagsChanged(_ event: NSEvent) -> NSEvent? {    // If we are in cycle mode, releasing modifiers triggers a selection
    if state == .cycle && allModifiersReleased(event) {
      let modifierFlags = NSEvent.ModifierFlags.currentModifierFlags
      DispatchQueue.main.async {
        AppState.shared.select(flags: modifierFlags)
      }
      return nil
    }

    // Otherwise if in opening mode, enter toggle mode
    if state == .opening && allModifiersReleased(event) {
      state = .toggle
      return event
    }

    return event
  }

  private func isHotKeyCode(_ keyCode: Int) -> Bool {
    guard let shortcut = KeyboardShortcuts.Name.popup.shortcut else {
      return false
    }

    return shortcut.key?.rawValue == keyCode
  }

  private func isHotKeyModifiers(_ modifiers: NSEvent.ModifierFlags) -> Bool {
    guard let shortcut = KeyboardShortcuts.Name.popup.shortcut else {
      return false
    }

    return modifiers.intersection(.deviceIndependentFlagsMask) ==
      shortcut.modifiers.intersection(.deviceIndependentFlagsMask)
  }

  private func allModifiersReleased(_ event: NSEvent) -> Bool {
    return event.modifierFlags.isDisjoint(with: .deviceIndependentFlagsMask)
  }
}
