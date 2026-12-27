// swiftlint:disable file_length
import AppKit.NSRunningApplication
import Defaults
import Foundation
import Logging
import Observation
import Sauce
import Settings
import SwiftData

@Observable
class History: ItemsContainer { // swiftlint:disable:this type_body_length
  static let shared = History()
  let logger = Logger(label: "com.young1108.Filo")

  var pasteStack: PasteStack?
  private(set) var trashItems: [HistoryItem] = []
  @ObservationIgnored private var expiryTask: Task<Void, Never>?
  static let retention: TimeInterval = 3600

  var items: ConcatenatedCollection<HistoryItemDecorator> {
    switch Defaults[.pinTo] {
    case .top:
      ConcatenatedCollection(pinnedItems, unpinnedItems)
    case .bottom:
      ConcatenatedCollection(unpinnedItems, pinnedItems)
    }
  }
  var pinnedItems: [HistoryItemDecorator] {
    searchQuery.isEmpty ? allPinnedItems : filteredPinnedItems
  }
  var unpinnedItems: [HistoryItemDecorator] {
    searchQuery.isEmpty ? allUnpinnedItems : filteredUnpinnedItems
  }
  var availablePins: [String] { pinManager.availablePins }

  var firstPinnedItem: HistoryItemDecorator? { pinnedItems.first }
  var firstUnpinnedItem: HistoryItemDecorator? { unpinnedItems.first }

  var searchQuery: String = "" {
    didSet(previousSearchQuery) {
      guard searchQuery != previousSearchQuery else { return }
      updateSearchResults()
      let state = AppState.shared
      if searchQuery.isEmpty {
        state.navigator.select(item: firstUnpinnedItem ?? firstPinnedItem)
      } else {
        state.navigator.highlightFirst()
      }
      if !state.isStackLayout { state.popup.needsResize = true }
    }
  }

  var pressedShortcutItem: HistoryItemDecorator? {
    guard let event = NSApp.currentEvent else {
      return nil
    }

    let modifierFlags = event.modifierFlags
      .intersection(.deviceIndependentFlagsMask)
      .subtracting(.capsLock)

    guard HistoryItemAction(modifierFlags) != .unknown else {
      return nil
    }

    let key = Sauce.shared.key(for: Int(event.keyCode))
    return pinnedItems.first { $0.shortcuts.contains(where: { $0.key == key }) }
  }

  private let search = Search()
  private let sorter = Sorter()
  @ObservationIgnored private var numberedItems: [HistoryItemDecorator] = []
  private let pinManager = PinManager()
  private var allPinnedItems: [HistoryItemDecorator] { pinManager.pinnedItems }
  private var allUnpinnedItems: [HistoryItemDecorator] = []
  private var filteredPinnedItems: [HistoryItemDecorator] = []
  private var filteredUnpinnedItems: [HistoryItemDecorator] = []

  @ObservationIgnored
  private var sessionLog: [Int: HistoryItem] = [:]

#if DEBUG
  static let isRunningUnitTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
#endif

  init() {
    #if DEBUG
    guard !Self.isRunningUnitTests else { return }
    #endif

    Task {
      for await _ in Defaults.updates(.pasteByDefault, initial: false) {
        updateShortcuts()
      }
    }

    Task {
      for await _ in Defaults.updates(.sortBy, initial: false) {
        try? await load()
      }
    }

    Task {
      for await _ in Defaults.updates(.pinTo, initial: false) {
        try? await load()
      }
    }

    Task {
      for await _ in Defaults.updates(.showSpecialSymbols, initial: false) {
        updateTitlesForSpecialSymbols()
      }
    }

    Task {
      for await _ in Defaults.updates(.imageMaxHeight, initial: false) {
        for item in items {
          item.cleanupImages()
        }
      }
    }
  }

  @MainActor
  func load() async throws {
    let descriptor = FetchDescriptor<HistoryItem>(predicate: #Predicate { $0.deletedAt == nil })
    trashItems = try Storage.shared.context.fetch(FetchDescriptor<HistoryItem>(
      predicate: #Predicate { $0.deletedAt != nil }, sortBy: [SortDescriptor(\.deletedAt, order: .reverse)]
    ))
    purgeExpired()
    let results = try Storage.shared.context.fetch(descriptor)
    let decorators = sorter.sort(results).map { HistoryItemDecorator($0) }
    pinManager.load(from: decorators)
    allUnpinnedItems = decorators.filter(\.isUnpinned)
    filteredPinnedItems = []
    filteredUnpinnedItems = []

    limitHistorySize(to: Defaults[.size])

    if !searchQuery.isEmpty { updateSearchResults() }
    updateShortcuts()
    // Ensure that panel size is proper *after* loading all items.
    Task {
      AppState.shared.popup.needsResize = true
    }
  }

  @MainActor
  private func limitHistorySize(to maxSize: Int) {
    if allUnpinnedItems.count >= maxSize {
      allUnpinnedItems[maxSize...].forEach(delete)
    }
  }

  @MainActor
  func insertIntoStorage(_ item: HistoryItem) throws {
    Storage.shared.context.insert(item)
    Storage.shared.context.processPendingChanges()
    try? Storage.shared.context.save()
  }

  @discardableResult
  @MainActor
  func add(_ item: HistoryItem) -> HistoryItemDecorator {
    if #available(macOS 15.0, *) {
      try? History.shared.insertIntoStorage(item)
    } else {
      // On macOS 14 the history item needs to be inserted into storage directly after creating it.
      // It was already inserted after creation in Clipboard.swift
    }

    var replacedPinnedItem: HistoryItemDecorator?
    if let existingHistoryItem = findSimilarItem(item) {
      if isModified(item) == nil {
        transferContents(from: existingHistoryItem, to: item)
      }
      item.firstCopiedAt = existingHistoryItem.firstCopiedAt
      item.numberOfCopies += existingHistoryItem.numberOfCopies
      item.pin = existingHistoryItem.pin
      item.title = existingHistoryItem.title
      if !item.fromFilo {
        item.application = existingHistoryItem.application
      }
      logger.debug("Removing duplicate clipboard item")
      if let existingDecorator = firstStoredItem(where: { $0.item == existingHistoryItem }) {
        cleanup(existingDecorator)
        allUnpinnedItems.removeAll { $0 == existingDecorator }
        if existingDecorator.isPinned {
          replacedPinnedItem = existingDecorator
        }
      }
      deleteFromStorage(existingHistoryItem)
    } else {
      Task {
        Notifier.notify(body: item.title, sound: .write)
      }
    }

    // Remove exceeding items. Do this after the item is added to avoid removing something
    // if a duplicate was found as then the size already stayed the same.
    limitHistorySize(to: item.pin == nil ? Defaults[.size] - 1 : Defaults[.size])

    sessionLog[Clipboard.shared.changeCount] = item

    let itemDecorator: HistoryItemDecorator
    if let pin = item.pin {
      itemDecorator = HistoryItemDecorator(item, shortcuts: KeyShortcut.create(character: pin))
      if let replacedPinnedItem {
        pinManager.replace(replacedPinnedItem, with: itemDecorator)
      } else {
        pinManager.add(itemDecorator)
      }
    } else {
      itemDecorator = HistoryItemDecorator(item)
      insertUnpinned(itemDecorator)
    }

    if searchQuery.isEmpty {
      updateUnpinnedShortcuts()
    } else {
      updateSearchResults()
    }
    AppState.shared.popup.needsResize = true
    return itemDecorator
  }

  @MainActor
  private func withLogging(_ msg: String, _ block: () throws -> Void) rethrows {
    func dataCounts() -> String {
      let historyItemCount = try? Storage.shared.context.fetchCount(FetchDescriptor<HistoryItem>())
      let historyContentCount = try? Storage.shared.context.fetchCount(FetchDescriptor<HistoryItemContent>())
      return "HistoryItem=\(historyItemCount ?? 0) HistoryItemContent=\(historyContentCount ?? 0)"
    }

    logger.info("\(msg) Before: \(dataCounts())")
    try? block()
    logger.info("\(msg) After: \(dataCounts())")
  }

  @MainActor
  func clear() {
    withLogging("Clearing history") {
      allUnpinnedItems.forEach(cleanup)
      allUnpinnedItems.removeAll()
      numberedItems = []
      filteredUnpinnedItems.removeAll()
      sessionLog.removeValues { $0.pin == nil }

      try? Storage.shared.context.transaction {
        try? Storage.shared.context.delete(
          model: HistoryItem.self,
          where: #Predicate { $0.pin == nil && $0.deletedAt == nil }
        )
        try? Storage.shared.context.delete(
          model: HistoryItemContent.self,
          where: #Predicate { $0.item?.pin == nil && $0.item?.deletedAt == nil }
        )
      }
      Storage.shared.context.processPendingChanges()
      try? Storage.shared.context.save()
    }

    Clipboard.shared.clear()
    AppState.shared.popup.close()
    Task {
      AppState.shared.popup.needsResize = true
    }
  }

  @MainActor
  func clearAll() {
    expiryTask?.cancel()
    trashItems = []
    withLogging("Clearing all history") {
      allPinnedItems.forEach(cleanup)
      allUnpinnedItems.forEach(cleanup)
      allUnpinnedItems.removeAll()
      numberedItems = []
      filteredPinnedItems.removeAll()
      filteredUnpinnedItems.removeAll()
      pinManager.removeAll()
      sessionLog.removeAll()

      do {
        let context = Storage.shared.context
        try context.transaction {
          // Bulk deletion cannot remove children with live inverse relationships.
          try context.delete(
            model: HistoryItemContent.self,
            where: #Predicate { $0.item == nil }
          )
          try context.delete(model: HistoryItem.self)
          try context.delete(model: HistoryItemContent.self)
        }
      } catch {
        logger.error("Failed to clear storage: \(String(reflecting: error))")
      }
      Storage.shared.context.processPendingChanges()
      try? Storage.shared.context.save()
    }

    Clipboard.shared.clear()
    AppState.shared.popup.close()
    Task {
      AppState.shared.popup.needsResize = true
    }
  }

  @MainActor
  func delete(_ item: HistoryItemDecorator?) {
    guard let item else { return }

    cleanup(item)
    withLogging("Removing history item") {
      deleteFromStorage(item.item)
      Storage.shared.context.processPendingChanges()
      try? Storage.shared.context.save()
    }

    pinManager.remove(item)
    allUnpinnedItems.removeAll { $0 == item }
    filteredPinnedItems.removeAll { $0 == item }
    filteredUnpinnedItems.removeAll { $0 == item }
    sessionLog.removeValues { $0 == item.item }

    updateUnpinnedShortcuts()
    Task {
      AppState.shared.popup.needsResize = true
    }
  }

  @MainActor
  private func transferContents(from existingItem: HistoryItem, to newItem: HistoryItem) {
    deleteContents(of: newItem)
    newItem.contents = existingItem.contents
    existingItem.contents = []
  }

  @MainActor
  private func deleteFromStorage(_ item: HistoryItem) {
    deleteContents(of: item)
    Storage.shared.context.delete(item)
  }

  @MainActor
  private func deleteContents(of item: HistoryItem) {
    item.contents.forEach(Storage.shared.context.delete)
  }

  @MainActor
  private func cleanup(_ item: HistoryItemDecorator) {
    item.cleanupImages()
  }

  @MainActor
  func select(_ item: HistoryItemDecorator?, flags modifierFlags: NSEvent.ModifierFlags) {
    guard let item else {
      return
    }

    if modifierFlags.isEmpty {
      AppState.shared.popup.close()
      Clipboard.shared.copy(item.item, removeFormatting: Defaults[.removeFormattingByDefault])
      if Defaults[.pasteByDefault] {
        Clipboard.shared.paste()
      }
    } else {
      switch HistoryItemAction(modifierFlags) {
      case .copy:
        AppState.shared.popup.close()
        Clipboard.shared.copy(item.item)
      case .paste:
        AppState.shared.popup.close()
        Clipboard.shared.copy(item.item)
        Clipboard.shared.paste()
      case .pasteWithoutFormatting:
        AppState.shared.popup.close()
        Clipboard.shared.copy(item.item, removeFormatting: true)
        Clipboard.shared.paste()
      case .unknown:
        return
      }
    }

    Task {
      searchQuery = ""
    }
  }

  @MainActor
  func startPasteStack(selection: inout Selection<HistoryItemDecorator>, flags modifierFlags: NSEvent.ModifierFlags) {
    guard AppState.shared.multiSelectionEnabled else { return }
    guard let item = selection.first else { return }
    guard Accessibility.check() else {
      AppState.shared.popup.close()
      return
    }
    PasteStack.initializeIfNeeded()

    let stack = PasteStack(items: selection.items, modifierFlags: modifierFlags)
    pasteStack = stack

    logger.info("Initialising PasteStack with \(stack.items.count) items")

    if modifierFlags.isEmpty {
      AppState.shared.popup.close()
      Clipboard.shared.copy(item.item, removeFormatting: Defaults[.removeFormattingByDefault])
    } else {
      switch HistoryItemAction(modifierFlags) {
      case .copy:
        AppState.shared.popup.close()
        Clipboard.shared.copy(item.item)
      case .paste:
        AppState.shared.popup.close()
        Clipboard.shared.copy(item.item)
      case .pasteWithoutFormatting:
        AppState.shared.popup.close()
        Clipboard.shared.copy(item.item, removeFormatting: true)
        Clipboard.shared.paste()
      case .unknown:
        return
      }
    }

    Task {
      searchQuery = ""
    }
  }

  func handlePasteStack() {
    guard let stack = pasteStack else {
      return
    }

    guard !stack.items.isEmpty else {
      pasteStack = nil
      logger.info("PasteStack is empty")
      return
    }

    stack.items.removeFirst()

    guard let item = stack.items.first else {
      pasteStack = nil
      logger.info("PasteStack is empty")
      return
    }

    Task {
      if stack.modifierFlags.isEmpty {
        Clipboard.shared.copy(item.item, removeFormatting: Defaults[.removeFormattingByDefault])
      } else {
        switch HistoryItemAction(stack.modifierFlags) {
        case .copy:
          Clipboard.shared.copy(item.item)
        case .paste:
          Clipboard.shared.copy(item.item)
        case .pasteWithoutFormatting:
          Clipboard.shared.copy(item.item, removeFormatting: true)
        case .unknown:
          return
        }
      }
    }
  }

  func interruptPasteStack() {
    guard pasteStack != nil else {
      return
    }
    logger.info("Interrupting PasteStack")
    pasteStack = nil
  }

  @MainActor
  func togglePin(_ item: HistoryItemDecorator?) {
    guard let item else { return }

    let wasPinned = item.isPinned
    pinManager.toggle(item)
    guard item.isPinned != wasPinned else { return }

    if wasPinned {
      insertUnpinned(item)
    } else {
      allUnpinnedItems.removeAll { $0 == item }
    }

    searchQuery = ""
    updateUnpinnedShortcuts()
    if item.isUnpinned {
      AppState.shared.navigator.scrollTarget = item.id
    }
  }

  @MainActor
  func movePin(from source: IndexSet, to destination: Int) {
    guard searchQuery.isEmpty else { return }
    pinManager.move(from: source, to: destination)
  }

  @MainActor
  func updatePin(_ item: HistoryItem, to pin: String) {
    guard let itemDecorator = firstStoredItem(where: { $0.item.id == item.id }) else { return }

    let wasPinned = itemDecorator.isPinned
    pinManager.updatePin(of: itemDecorator, to: pin)
    if !wasPinned && itemDecorator.isPinned {
      allUnpinnedItems.removeAll { $0 == itemDecorator }
    }
    updateShortcuts()
  }

  @MainActor
  private func findSimilarItem(_ item: HistoryItem) -> HistoryItem? {
    if let duplicate = firstStoredItem(where: { $0.item != item && $0.item.supersedes(item) }) {
      return duplicate.item
    }

    return isModified(item)
  }

  private func isModified(_ item: HistoryItem) -> HistoryItem? {
    if let modified = item.modified, sessionLog.keys.contains(modified) {
      return sessionLog[modified]
    }

    return nil
  }

  private func updateSearchResults() {
    // 清掉上轮命中项，避免连续缩小查询范围、再清空时残留高亮。
    for item in filteredPinnedItems where item.attributedTitle != nil { item.attributedTitle = nil }
    for item in filteredUnpinnedItems where item.attributedTitle != nil { item.attributedTitle = nil }
    if searchQuery.isEmpty {
      filteredPinnedItems = []
      filteredUnpinnedItems = []
    } else {
      let query = ClipQuery(searchQuery)
      filteredPinnedItems = filteredItems(from: search.search(query, within: allPinnedItems))
      filteredUnpinnedItems = filteredItems(from: search.search(query, within: allUnpinnedItems))
    }
    updateUnpinnedShortcuts()
  }

  /// Re-runs filtering and highlighting. Used after an inline edit changes
  /// item content while a search query is active.
  @MainActor
  func refreshSearchResults() {
    guard !searchQuery.isEmpty else { return }
    updateSearchResults()
    let navigator = AppState.shared.navigator
    if navigator.leadHistoryItem.map({ items.contains($0) }) != true {
      navigator.highlightFirst()
    }
  }

  private func filteredItems(from results: [Search.SearchResult]) -> [HistoryItemDecorator] {
    results.map { result in
      let item = result.object
      item.highlight(result.ranges.isEmpty ? "" : searchQuery, result.ranges)

      return item
    }
  }

  private func firstStoredItem(
    where predicate: (HistoryItemDecorator) -> Bool
  ) -> HistoryItemDecorator? {
    allPinnedItems.first(where: predicate) ?? allUnpinnedItems.first(where: predicate)
  }

  private func insertUnpinned(_ item: HistoryItemDecorator) {
    let sortedItems = sorter.sort(allUnpinnedItems.map(\.item) + [item.item])
    guard let index = sortedItems.firstIndex(of: item.item) else { return }
    allUnpinnedItems.insert(item, at: index)
  }

  private func updateShortcuts() {
    for item in pinManager.pinnedItems {
      if let pin = item.item.pin {
        item.shortcuts = KeyShortcut.create(character: pin)
      }
    }

    updateUnpinnedShortcuts()
  }

  @MainActor
  private func updateTitlesForSpecialSymbols() {
    for item in items where item.item.imageData == nil {
      updateTitle(item: item, title: item.item.generateTitle())
    }
  }

  @MainActor
  private func updateTitle(item: HistoryItemDecorator, title: String) {
    item.title = title
    item.item.title = title
  }

  func numberedItem(at index: Int) -> HistoryItemDecorator? {
    guard numberedItems.indices.contains(index) else { return nil }
    return numberedItems[index]
  }

  private func updateUnpinnedShortcuts() {
    let next = Array(unpinnedItems.lazy.filter(\.isVisible).prefix(KeyShortcut.numbers.count))
    for item in numberedItems where item.isUnpinned && !next.contains(item) {
      item.shortcuts = []
    }
    for (offset, item) in next.enumerated() {
      let shortcuts = [KeyShortcut(key: KeyShortcut.numbers[offset])]
      if !item.shortcuts.elementsEqual(shortcuts, by: { $0.key == $1.key && $0.modifierFlags == $1.modifierFlags }) {
        item.shortcuts = shortcuts
      }
    }
    numberedItems = next
  }
}

extension History {
  @MainActor
  func trashAll() {
    guard trash(allPinnedItems + allUnpinnedItems) else { return }
    Clipboard.shared.clear()
    AppState.shared.popup.close()
  }

  @MainActor
  @discardableResult
  func trash(_ entries: [HistoryItemDecorator], at now: Date = .now) -> Bool {
    let removed = entries.filter { $0.item.modelContext != nil && $0.item.deletedAt == nil }
    guard !removed.isEmpty else { return false }
    for entry in removed { entry.item.deletedAt = now }
    do {
      try Storage.shared.context.save()
    } catch {
      for entry in removed { entry.item.deletedAt = nil }
      NSSound.beep()
      return false
    }
    moveToTrash(removed)
    return true
  }

  @MainActor
  private func moveToTrash(_ removed: [HistoryItemDecorator]) {
    let ids = Set(removed.map(\.id))
    let navigator = AppState.shared.navigator
    let selected = navigator.leadHistoryItem
    let next = selected.flatMap { nearestVisible(to: $0) { !ids.contains($0.id) } }
    for entry in removed {
      cleanup(entry)
      pinManager.remove(entry)
    }
    allUnpinnedItems.removeAll { ids.contains($0.id) }
    sessionLog.removeValues { $0.deletedAt != nil }
    trashItems.insert(contentsOf: removed.map(\.item), at: 0)
    updateSearchResults()
    if let selected, ids.contains(selected.id) { navigator.select(item: next) }
    AppState.shared.popup.needsResize = true
    scheduleExpiry()
  }

  @MainActor
  @discardableResult
  func restore(_ item: HistoryItem, now: Date = .now) -> Bool {
    guard let date = item.deletedAt, trashItems.contains(item) else { return false }
    guard date.addingTimeInterval(Self.retention) > now else {
      purgeExpired(now: now)
      return false
    }
    let pin = item.pin
    if let pin, !availablePins.contains(pin) { item.pin = nil }
    // 恢复和腾出容量在同一次保存中完成，避免按排序规则再次淘汰刚恢复的项目。
    let displaced = item.pin == nil && allUnpinnedItems.count >= Defaults[.size]
      ? allUnpinnedItems.last : nil
    displaced?.item.deletedAt = now
    item.deletedAt = nil
    do {
      try Storage.shared.context.save()
    } catch {
      item.deletedAt = date
      item.pin = pin
      displaced?.item.deletedAt = nil
      NSSound.beep()
      return false
    }
    trashItems.removeAll { $0 == item }
    let entry = HistoryItemDecorator(item)
    if entry.isPinned {
      pinManager.add(entry)
    } else {
      if let displaced { moveToTrash([displaced]) }
      insertUnpinned(entry)
    }
    updateSearchResults()
    updateShortcuts()
    AppState.shared.popup.needsResize = true
    scheduleExpiry()
    return true
  }

  @MainActor
  func purgeExpired(now: Date = .now) {
    let cutoff = now.addingTimeInterval(-Self.retention)
    let expired = trashItems.filter { ($0.deletedAt ?? .distantFuture) <= cutoff }
    if !expired.isEmpty {
      let context = Storage.shared.context
      do {
        try context.save()
        trashItems.removeAll { ($0.deletedAt ?? .distantFuture) <= cutoff }
        for item in expired { deleteFromStorage(item) }
        try context.save()
      } catch {
        context.rollback()
        trashItems = (try? context.fetch(FetchDescriptor<HistoryItem>(
          predicate: #Predicate { $0.deletedAt != nil }
        ))) ?? expired
        logger.error("Trash cleanup failed")
      }
    }
    scheduleExpiry()
  }

  // 只为最近一次到期安排任务，按墙上时间计算，唤醒后立即重新核对。
  private func scheduleExpiry() {
    expiryTask?.cancel()
    guard let date = trashItems.compactMap(\.deletedAt).min() else { return }
    let delay = max(1, date.timeIntervalSinceNow + Self.retention)
    expiryTask = Task { [weak self] in
      do { try await Task.sleep(for: .seconds(delay)) } catch { return }
      self?.purgeExpired()
    }
  }
}
