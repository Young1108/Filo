import AppKit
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
    var practice = GuidePractice()
    practice.query = "fiLO"
    #expect(practice.results == ["Filo"])
    practice.query = "nothing"
    #expect(practice.results.isEmpty)
    practice.query = ""
    #expect(practice.results.count == 3)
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
    func key(_ code: UInt16, _ chars: String) async throws {
      let event = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
        timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber, context: nil,
        characters: chars, charactersIgnoringModifiers: chars, isARepeat: false, keyCode: code))
      NSApp.sendEvent(event)
      try await Task.sleep(for: .milliseconds(200))
    }
    for layout in LayoutMode.allCases {
      Defaults[.layoutMode] = layout
      history.clearAll()
      for title in ["first", "second"] {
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
      try await key(3, "f")
      try #require(history.searchQuery == "f")
      try await key(51, "\u{7f}")
      try #require(history.searchQuery.isEmpty)
      #expect(history.trashItems.isEmpty)
      let selected = try #require(state.navigator.leadHistoryItem)
      try await key(51, "\u{7f}")
      #expect(history.trashItems == [selected.item])
      #expect(history.items.count == 1)
      #expect(state.navigator.leadHistoryItem != selected)
      panel.close()
    }
  }
}
