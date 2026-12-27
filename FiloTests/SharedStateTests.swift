import AppKit
import SwiftUI
import SwiftData
import Defaults
import Darwin
import Testing
@testable import Filo

@Suite(.serialized)
enum SharedStateTests {}

extension SharedStateTests {
  @MainActor
  final class PopupTests {
    @Test("Closing the popup clears a stale search query")
    func closingPopupClearsSearch() {
      let history = History.shared
      history.searchQuery = "47"

      AppState.shared.popup.reset()

      #expect(history.searchQuery.isEmpty)
    }
  }
}

extension SharedStateTests {
  @Test("200 entries, typed query to matching selection")
  @MainActor
  static func searchLatency() async throws {
    try #require(AppDelegate.isTesting && History.isRunningUnitTests)
    let history = History.shared
    let context = Storage.shared.context
    history.clearAll()
    defer { history.searchQuery = ""; history.clearAll() }
    for i in 0..<200 {
      let item = HistoryItem()
      item.title = "设计评审 / Meeting \(i) / code-\(1000 + i)"
      context.insert(item)
    }
    try context.save()
    try await history.load()
    #expect(history.unpinnedItems.count == 200)
    var samples: [Double] = []
    var usage = rusage()
    getrusage(RUSAGE_SELF, &usage)
    let initialPeak = usage.ru_maxrss
    let cpu = clock()
    for i in 0..<20 {
      let term = "code-\(1010 + i)"
      let start = ContinuousClock.now
      history.searchQuery = term
      while history.firstUnpinnedItem?.title.hasSuffix(term) != true ||
              AppState.shared.navigator.leadHistoryItem?.title.hasSuffix(term) != true {
        if start.duration(to: .now) > .seconds(2) {
          Issue.record("Search timed out")
          return
        }
        try await Task.sleep(for: .milliseconds(1))
      }
      let elapsed = start.duration(to: .now).components
      samples.append(Double(elapsed.seconds) * 1000 + Double(elapsed.attoseconds) / 1e15)
    }
    #expect(samples.sorted()[18] < 100)
    let cpuMS = Double(clock() - cpu) * 1000 / Double(CLOCKS_PER_SEC)
    getrusage(RUSAGE_SELF, &usage)
    print("QUERY_HOST cpu_ms=\(cpuMS) peak_bytes=\(usage.ru_maxrss) peak_growth=\(usage.ru_maxrss - initialPeak)")
    print("QUERY_MS median=\(samples.sorted()[9]) p95=\(samples.sorted()[18])")
  }
}

extension SharedStateTests {
  @MainActor
  @Test("Stack row responds to mouse wheel scrolling",
        .enabled(if: ProcessInfo.processInfo.environment["FILO_PANEL_TEST"] == "1"))
  static func stackWheelScrolling() async throws {
    try #require(AppDelegate.isTesting && History.isRunningUnitTests)
    let state = AppState.shared
    let history = state.history
    let panel = try #require(state.appDelegate?.panel)
    let previous = Defaults[.layoutMode]
    state.debugSuppressAutoClose = true
    Defaults[.layoutMode] = .stack
    history.clearAll()
    defer {
      panel.close()
      state.debugSuppressAutoClose = false
      history.clearAll()
      Defaults[.layoutMode] = previous
    }
    for index in 0..<12 {
      let item = HistoryItem()
      Storage.shared.context.insert(item)
      item.title = "Stack item \(index)"
      item.contents = [HistoryItemContent(type: NSPasteboard.PasteboardType.string.rawValue,
                                          value: Data(item.title.utf8))]
      item.lastCopiedAt = .now.addingTimeInterval(-Double(index))
    }
    try Storage.shared.context.save()
    try await history.load()
    panel.open(height: StackLayout.panelHeight())
    try await Task.sleep(for: .milliseconds(500))

    func scrollViews(in view: NSView) -> [NSScrollView] {
      (view as? NSScrollView).map { [$0] } ?? [] + view.subviews.flatMap(scrollViews)
    }
    let contentView = try #require(panel.contentView)
    let scrollViews = scrollViews(in: contentView)
    let scrollView = try #require(scrollViews.first {
      ($0.documentView?.frame.width ?? 0) > $0.contentView.bounds.width + 1
    })
    let clipView = scrollView.contentView
    let maxOffsetX = try #require(scrollView.documentView).frame.width - clipView.bounds.width
    state.navigator.scrollTarget = nil
    var initialOffsetX = clipView.bounds.origin.x
    for _ in 0..<20 {
      clipView.scroll(to: NSPoint(x: maxOffsetX / 2, y: clipView.bounds.origin.y))
      scrollView.reflectScrolledClipView(clipView)
      try await Task.sleep(for: .milliseconds(25))
      initialOffsetX = clipView.bounds.origin.x
      if abs(initialOffsetX - maxOffsetX / 2) < 1 {
        break
      }
    }
    #expect(abs(initialOffsetX - maxOffsetX / 2) < 1)

    let rectInWindow = scrollView.convert(scrollView.bounds, to: nil)
    let rectOnScreen = panel.convertToScreen(rectInWindow)
    let mainHeight = NSScreen.screens.first?.frame.height ?? 0
    let point = CGPoint(x: rectOnScreen.midX, y: mainHeight - rectOnScreen.midY)
    let cgEvent = try #require(CGEvent(
      scrollWheelEvent2Source: CGEventSource(stateID: .hidSystemState),
      units: .line,
      wheelCount: 1,
      wheel1: 5,
      wheel2: 0,
      wheel3: 0
    ))
    cgEvent.location = point
    let event = try #require(NSEvent(cgEvent: cgEvent))
    NSApp.postEvent(event, atStart: false)
    try await Task.sleep(for: .milliseconds(900))

    let finalOffsetX = clipView.bounds.origin.x
    #expect(abs(finalOffsetX - initialOffsetX) > 1)
    #expect(finalOffsetX >= 0 && finalOffsetX <= maxOffsetX)

    let scrubber = StackScrollController()
    scrubber.attach(scrollView)
    try await Task.sleep(for: .milliseconds(100))
    scrubber.scroll(toProgress: 0.75)
    #expect(abs(clipView.bounds.origin.x - maxOffsetX * 0.75) < 1)
    #expect(abs(scrubber.metrics.progress - 0.75) < 0.01)
    scrubber.step(by: 0.5)
    #expect(scrubber.metrics.progress == 1)
    scrubber.detach()
  }

  @Test("Stack scroll metrics report bounded progress")
  static func stackScrollMetrics() {
    let start = StackScrollMetrics(viewportWidth: 400, contentWidth: 1000, offsetX: -20)
    let middle = StackScrollMetrics(viewportWidth: 400, contentWidth: 1000, offsetX: 300)
    let end = StackScrollMetrics(viewportWidth: 400, contentWidth: 1000, offsetX: 900)
    let fits = StackScrollMetrics(viewportWidth: 1000, contentWidth: 400, offsetX: 0)

    #expect(start.maxOffsetX == 600)
    #expect(start.progress == 0)
    #expect(middle.progress == 0.5)
    #expect(end.progress == 1)
    #expect(!fits.isScrollable)
  }

  @MainActor
  @Test("Native stack receives the first keystroke, filters, previews and reopens cleanly",
        .enabled(if: ProcessInfo.processInfo.environment["FILO_PANEL_TEST"] == "1"))
  static func stackInteraction() async throws {
    try #require(AppDelegate.isTesting && History.isRunningUnitTests)
    let state = AppState.shared
    let history = state.history
    let panel = try #require(state.appDelegate?.panel)
    let previous = Defaults[.layoutMode]
    state.debugSuppressAutoClose = true
    Defaults[.layoutMode] = .stack
    history.clearAll()
    defer {
      panel.close()
      panel.appearance = nil
      state.debugSuppressAutoClose = false
      history.clearAll()
      Defaults[.layoutMode] = previous
    }
    let samples = ["周五设计评审\n下午三点，三楼会议室", "https://developer.apple.com/design/resources",
                   "#4967DF", "let clips = history\n  .filter { $0.isPinned }\n  .prefix(5)", "Filo · Local search"]
    for (index, sample) in samples.enumerated() {
      let item = HistoryItem()
      Storage.shared.context.insert(item)
      item.contents = [HistoryItemContent(type: NSPasteboard.PasteboardType.string.rawValue,
                                          value: Data(sample.utf8))]
      if index == 3 {
        item.contents = [HistoryItemContent(type: NSPasteboard.PasteboardType.tiff.rawValue,
                                            value: NSApp.applicationIconImage.tiffRepresentation)]
        item.title = "Icon"
      } else {
        item.title = item.generateTitle()
      }
      item.application = ["com.apple.Notes", "com.apple.Safari", "com.apple.Preview",
                          "com.apple.dt.Xcode", "com.apple.TextEdit"][index]
      item.lastCopiedAt = .now.addingTimeInterval(-Double(index * 90))
    }
    try Storage.shared.context.save()
    try await history.load()
    func key(_ code: UInt16, _ chars: String) throws {
      let event = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
        timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber, context: nil,
        characters: chars, charactersIgnoringModifiers: chars, isARepeat: false, keyCode: code))
      NSApp.sendEvent(event)
    }
    panel.appearance = NSAppearance(named: .aqua)
    panel.open(height: StackLayout.panelHeight())
    if let screen = panel.screen, screen.visibleFrame.width > 1220 {
      panel.setContentSize(NSSize(width: 1214, height: StackLayout.panelHeight()))
      panel.setFrameOrigin(StackLayout.panelOrigin(for: screen, size: panel.frame.size))
    }
    try await Task.sleep(for: .milliseconds(400))
    #expect(panel.isPresented)
    try #require(history.searchQuery.isEmpty)
    print("STACK_WINDOW", panel.windowNumber)
    try await Task.sleep(for: .milliseconds(300))
    state.navigator.select(item: history.firstUnpinnedItem)
    try key(124, "\u{f703}")
    try await Task.sleep(for: .milliseconds(200))
    #expect(state.navigator.leadHistoryItem?.title == samples[1])
    try key(3, "f")
    try await Task.sleep(for: .milliseconds(220))
    try #require(history.searchQuery.elementsEqual("f"))
    for (code, character) in [(34, "i"), (37, "l"), (31, "o"), (49, " ")] {
      try key(UInt16(code), character)
      try await Task.sleep(for: .milliseconds(30))
    }
    try await Task.sleep(for: .milliseconds(350))
    try #require(history.searchQuery.elementsEqual("filo "))
    #expect(history.unpinnedItems.count == 1)
    #expect(state.navigator.leadHistoryItem?.title == samples.last)
    try key(53, "\u{1b}")
    try await Task.sleep(for: .milliseconds(180))
    #expect(history.searchQuery.isEmpty)
    #expect(panel.isPresented)
    try key(49, " ")
    try await Task.sleep(for: .milliseconds(400))
    #expect(state.bubblePreview.state.isOpen)
    try key(53, "\u{1b}")
    try await Task.sleep(for: .milliseconds(160))
    #expect(!state.bubblePreview.state.isOpen)
    panel.appearance = NSAppearance(named: .darkAqua)
    try await Task.sleep(for: .milliseconds(300))
    panel.close()
    panel.open(height: StackLayout.panelHeight())
    try await Task.sleep(for: .milliseconds(150))
    #expect(history.searchQuery.isEmpty && !state.bubblePreview.state.isOpen)
  }
}

extension SharedStateTests {
  @Test("Status icon context menu shows the four ordered actions")
  @MainActor
  static func statusIconContextMenuShowsFourOrderedActions() {
    let menu = Footer().makeStatusMenu()
    let titles = menu.items.compactMap { ($0.representedObject as? FooterItem)?.title }

    #expect(menu.autoenablesItems == false)
    #expect(titles == ["trash_title", "preferences", "about", "quit"])
  }

  @Test("Status item single click opens the menu and double click opens preferences")
  @MainActor
  static func statusItemClickActions() {
    #expect(AppDelegate.statusItemAction(type: .leftMouseUp, clickCount: 1, modifierFlags: []) == .scheduleMenu)
    #expect(AppDelegate.statusItemAction(type: .rightMouseUp, clickCount: 1, modifierFlags: []) == .showMenu)
    #expect(AppDelegate.statusItemAction(type: .leftMouseUp, clickCount: 1, modifierFlags: .control) == .showMenu)
    #expect(AppDelegate.statusItemAction(type: .leftMouseUp, clickCount: 2, modifierFlags: []) == .openPreferences)
    #expect(AppDelegate.statusItemAction(
      type: .leftMouseUp,
      clickCount: 1,
      modifierFlags: [],
      hasPendingSingleClick: true
    ) == .openPreferences)
    #expect(AppDelegate.statusItemAction(type: .leftMouseUp, clickCount: 1, modifierFlags: .option) == .toggleIgnore)
  }

  @Test("Appearance themes map to system appearances and status menus")
  @MainActor
  static func appearanceThemes() {
    #expect(AppTheme.allCases == [.system, .light, .dark])
    #expect(AppTheme.system.appearance == nil)
    #expect(AppTheme.light.appearance?.name == .aqua)
    #expect(AppTheme.dark.appearance?.name == .darkAqua)
    #expect(Footer().makeStatusMenu().appearance?.name == Defaults[.theme].appearance?.name)
  }
}

extension SharedStateTests {
  @Test("Combined local filters honor date boundaries, OCR text and literal @ queries")
  @MainActor
  static func scopedSearch() throws {
    let calendar = Calendar.current
    let midnight = calendar.startOfDay(for: .now)
    let screenshot = HistoryItem()
    screenshot.application = "com.apple.Safari"
    screenshot.lastCopiedAt = midnight.addingTimeInterval(-1)
    screenshot.contents = [HistoryItemContent(type: NSPasteboard.PasteboardType.png.rawValue,
                                              value: Data([1]))]
    screenshot.title = "深圳运费报价"
    let note = HistoryItem()
    note.title = "@team 深圳运费报价"
    note.lastCopiedAt = midnight
    note.pin = "a"
    let entries = [screenshot, note].map { HistoryItemDecorator($0) }
    let engine = Search()
    func matches(_ term: String) -> [HistoryItemDecorator] {
      engine.search(string: term, within: entries).map(\.object)
    }
    #expect(matches("@昨天 @图片 @app:safari 运费") == [entries[0]])
    #expect(matches("@today @text @pin 报价") == [entries[1]])
    #expect(matches("@image @今天").isEmpty)
    #expect(matches("@team") == [entries[1]])
    #expect(matches("@file").isEmpty)
    #expect(matches("@image @pin").isEmpty)
    #expect(matches("@pin @image").isEmpty)
    #expect(ClipQuery("@app:").text == "@app:")
    #expect(StackSearchState(composing: true).isVisible(query: ""))
    #expect(!StackSearchState().isVisible(query: ""))
  }

  @Test("Card decoding bounds pixels and supports cancellation followed by another request")
  @MainActor
  static func cardDecoding() async throws {
    let data = try #require(NSApp.applicationIconImage.tiffRepresentation)
    let item = HistoryItem(contents: [HistoryItemContent(type: NSPasteboard.PasteboardType.tiff.rawValue, value: data)])
    let entry = HistoryItemDecorator(item)
    entry.ensureCardImage()
    entry.releaseCardImage()
    entry.ensureCardImage()
    try await entry.cardImageGenerationTask?.value
    let size = try #require(entry.cardImage?.pixelSize)
    #expect(size.width > 0 && size.width <= 440 && size.height <= 440)
    entry.releaseCardImage()
    #expect(entry.cardImage == nil && entry.cardImageGenerationTask == nil)
  }
}

extension SharedStateTests {
  @MainActor
  @Test("First-run practice filters only examples and exposes the application as a file URL")
  static func practiceGuide() throws {
    let count = Clipboard.shared.pasteboard.changeCount
    #expect(FiloShortcuts.defaultPopup.description == "⇧⌘C")
    let practice = GuidePractice()
    practice.query = "fiLO"
    #expect(practice.results == ["Filo"])
    practice.query = "nothing"
    #expect(practice.results.isEmpty)
    practice.query = ""
    #expect(practice.results.count == 3)
    let choseSecond = practice.choose(1)
    #expect(choseSecond)
    #expect(practice.picked == "developer.apple.com")
    practice.query = "@文本 apple"
    #expect(practice.picked == nil)
    let staleNumber = practice.choose(1)
    #expect(!staleNumber)
    let choseFirst = practice.choose(0)
    #expect(choseFirst)
    #expect(practice.picked == "developer.apple.com")
    for flags: NSEvent.ModifierFlags in [[], .option, .shift, [.option, .shift], [.command, .shift], .command] {
      let key = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags,
        timestamp: 0, windowNumber: 0, context: nil, characters: "2", charactersIgnoringModifiers: "2",
        isARepeat: false, keyCode: 19))
      #expect(KeyShortcut.numberIndex(for: key) == (flags == .command ? 1 : nil))
    }
    #expect(Accessibility.dragItem().hasItemConformingToTypeIdentifier("public.file-url"))
    #expect(Clipboard.shared.pasteboard.changeCount == count)
  }
}

extension SharedStateTests {
  @Test("List opens beside the pointer, flips at corners and stays on the pointer display")
  @MainActor
  static func cursorPlacement() {
    let bounds = NSRect(x: -1440, y: 40, width: 1440, height: 840)
    let size = NSSize(width: 450, height: 320)
    let center = NSPoint(x: bounds.midX, y: bounds.midY)
    let height = PopupPosition.cursorHeight(at: center, visibleFrame: bounds, minimum: 100)
    #expect(height < bounds.height / 2)
    #expect(height > size.height)
    for point in [NSPoint(x: -1410, y: 860), NSPoint(x: -20, y: 60),
                  NSPoint(x: -110, y: 875), NSPoint(x: -900, y: 400)] {
      let origin = PopupPosition.cursorOrigin(at: point, size: size, visibleFrame: bounds)
      let panel = NSRect(origin: origin, size: size)
      #expect(bounds.contains(panel))
      #expect(!panel.contains(point))
      #expect(min(abs(panel.minX - point.x), abs(panel.maxX - point.x)) <= 8)
      #expect(min(abs(panel.minY - point.y), abs(panel.maxY - point.y)) <= 8)
    }
  }
}

extension SharedStateTests {
  @Test("Trashed clips stay hidden across reloads and expire exactly at one hour")
  @MainActor
  static func trashRetention() async throws {
    try #require(AppDelegate.isTesting && History.isRunningUnitTests)
    let history = History.shared
    history.clearAll()
    defer { history.searchQuery = ""; history.clearAll() }
    let context = Storage.shared.context
    let item = HistoryItem()
    item.title = "retention-test"
    context.insert(item)
    try context.save()
    try await history.load()
    let entry = try #require(history.firstUnpinnedItem)
    let now = Date.now
    #expect(history.trash([entry], at: now))
    #expect(!history.trash([entry], at: now))
    try await history.load()
    #expect(history.items.isEmpty)
    #expect(history.trashItems == [item])
    #expect(history.restore(item, now: now.addingTimeInterval(3599)))
    let restored = try #require(history.firstUnpinnedItem)
    #expect(restored.item == item)
    #expect(history.trash([restored], at: now))
    #expect(!history.restore(item, now: now.addingTimeInterval(3600)))
    #expect(history.trashItems.isEmpty)
    #expect(try context.fetchCount(FetchDescriptor<HistoryItem>()) == 0)
  }
}

extension SharedStateTests {
  @Test("Restoring into a full history preserves both clips and their contents")
  @MainActor
  static func restoreAtCapacity() async throws {
    try #require(AppDelegate.isTesting && History.isRunningUnitTests)
    let history = History.shared
    let originalSize = Defaults[.size]
    Defaults[.size] = 1
    history.clearAll()
    defer { history.clearAll(); Defaults[.size] = originalSize }
    let context = Storage.shared.context
    for title in ["first", "second"] {
      let item = HistoryItem()
      item.title = title
      context.insert(item)
      item.contents = [HistoryItemContent(type: NSPasteboard.PasteboardType.string.rawValue,
                                          value: Data(title.utf8))]
      try context.save()
      try await history.load()
      if title == "first" {
        let first = try #require(history.firstUnpinnedItem)
        #expect(history.trash([first]))
      }
    }
    let first = try #require(history.trashItems.first)
    #expect(history.restore(first))
    try await history.load()
    #expect(history.firstUnpinnedItem?.title == "first")
    #expect(history.trashItems.first?.title == "second")
    #expect(history.trashItems.first?.contents.first?.value == Data("second".utf8))
    history.clear()
    try await history.load()
    #expect(history.trashItems.first?.contents.first?.value == Data("second".utf8))
  }
}

extension SharedStateTests {
  @MainActor
  @Test("Backspace edits search first, then trashes only the selected clip in each layout",
        .enabled(if: ProcessInfo.processInfo.environment["FILO_PANEL_TEST"] == "1"))
  static func panelBackspace() async throws {
    try #require(AppDelegate.isTesting && History.isRunningUnitTests)
    let state = AppState.shared
    let history = state.history
    let panel = try #require(state.appDelegate?.panel)
    let previous = Defaults[.layoutMode]
    state.debugSuppressAutoClose = true
    defer {
      panel.close()
      history.clearAll()
      state.debugSuppressAutoClose = false
      Defaults[.layoutMode] = previous
    }
    func key(_ code: UInt16, _ chars: String, modifiers: NSEvent.ModifierFlags = []) async throws {
      let event = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: modifiers,
        timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber, context: nil,
        characters: chars, charactersIgnoringModifiers: chars, isARepeat: false, keyCode: code))
      NSApp.sendEvent(event)
      try await Task.sleep(for: .milliseconds(200))
    }
    for layout in LayoutMode.allCases {
      Defaults[.layoutMode] = layout
      history.clearAll()
      for title in ["first 设计", "second 设计"] {
        let item = HistoryItem()
        Storage.shared.context.insert(item)
        item.title = title
        item.contents = [HistoryItemContent(type: NSPasteboard.PasteboardType.string.rawValue,
                                            value: Data(title.utf8))]
      }
      try Storage.shared.context.save()
      try await history.load()
      state.popup.open(height: 340)
      try await Task.sleep(for: .milliseconds(400))
      let field = try #require(panel.firstResponder as? NSTextView)
      let insertion = NSRange(location: NSNotFound, length: 0)
      field.setMarkedText("she", selectedRange: NSRange(location: 3, length: 0), replacementRange: insertion)
      try await Task.sleep(for: .milliseconds(80))
      #expect(state.searchVisible)
      field.insertText("设计", replacementRange: insertion)
      try await Task.sleep(for: .milliseconds(100))
      #expect(history.searchQuery == "设计")
      #expect(history.items.count == 2)
      history.searchQuery = ""
      try await Task.sleep(for: .milliseconds(100))
      try #require(panel.makeFirstResponder(nil))
      try await key(3, "f")
      try #require(history.searchQuery == "f")
      #expect(history.items.count == 1)
      #expect(history.firstUnpinnedItem?.title == "first 设计")
      try await key(51, "\u{7f}")
      try #require(history.searchQuery.isEmpty)
      #expect(history.trashItems.isEmpty)
      let selected = try #require(state.navigator.leadHistoryItem)
      try await key(51, "\u{7f}")
      #expect(history.trashItems == [selected.item])
      #expect(history.items.count == 1)
      #expect(state.navigator.leadHistoryItem != selected)
      try await key(3, "f", modifiers: .command)
      #expect(state.searchVisible)
      try await key(51, "\u{7f}")
      #expect(history.items.count == 1)
      let editor = try #require(panel.firstResponder as? NSTextView)
      editor.setMarkedText("she", selectedRange: NSRange(location: 3, length: 0), replacementRange: insertion)
      #expect(editor.hasMarkedText())
      editor.insertText("设计", replacementRange: insertion)
      try await Task.sleep(for: .milliseconds(100))
      #expect(history.searchQuery == "设计")
      #expect(history.items.count == 1)
      editor.insertText("稿", replacementRange: insertion)
      try await Task.sleep(for: .milliseconds(100))
      #expect(history.items.isEmpty)
      try await key(53, "\u{1b}")
      #expect(history.searchQuery.isEmpty && panel.isPresented)
      panel.close()
      #expect(!state.popup.searchRequested)
      state.popup.open(height: 340)
      try await Task.sleep(for: .milliseconds(350))
      let remaining = try #require(history.firstUnpinnedItem)
      history.searchQuery = "设计"
      try await key(18, "1", modifiers: .command)
      #expect(!panel.isPresented)
      #expect(Clipboard.shared.pasteboard.string(forType: .string) == remaining.title)
    }
  }
}


extension SharedStateTests {
  @MainActor
  @Test("Practice accepts the same numeric shortcuts without touching the clipboard",
        .enabled(if: ProcessInfo.processInfo.environment["FILO_PANEL_TEST"] == "1"))
  static func practiceWindow() async throws {
    try #require(AppDelegate.isTesting && History.isRunningUnitTests)
    let count = Clipboard.shared.pasteboard.changeCount
    let panel = WelcomePanel(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: false)
    panel.isReleasedWhenClosed = false
    panel.titlebarAppearsTransparent = true
    let practice = GuidePractice()
    panel.contentView = NSHostingView(rootView: WelcomeView(permissions: false, window: panel, practice: practice))
    panel.setContentSize(WelcomeView.size)
    panel.center()
    NSApp.activate(ignoringOtherApps: true)
    panel.makeKeyAndOrderFront(nil)
    defer { panel.close() }
    try await Task.sleep(for: .milliseconds(450))
    func command(_ code: UInt16, _ character: String) throws {
      let event = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: .command,
        timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber, context: nil,
        characters: character, charactersIgnoringModifiers: character, isARepeat: false, keyCode: code))
      panel.sendEvent(event)
    }
    try command(19, "2")
    #expect(practice.picked == "developer.apple.com")
    try command(3, "f")
    let field = try #require(panel.firstResponder as? NSTextView)
    field.insertText("apple", replacementRange: NSRange(location: NSNotFound, length: 0))
    try await Task.sleep(for: .milliseconds(200))
    #expect(practice.results == ["developer.apple.com"])
    #expect(practice.picked == nil)
    try command(18, "1")
    #expect(practice.picked == "developer.apple.com")
    #expect(Clipboard.shared.pasteboard.changeCount == count)
  }

}
