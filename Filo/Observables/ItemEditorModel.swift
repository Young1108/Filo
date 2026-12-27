import AppKit
import Observation
import SwiftUI

/// Editing state and save logic shared by the sheet editor (`ItemEditorView`)
/// and the stack bubble editor (`StackBubbleEditorView`).
@Observable
@MainActor
final class ItemEditorModel {
  let item: HistoryItemDecorator

  var editableTitle: String
  var editableContent: LargeTextView.EditorState
  var selectedPin: String?
  var availablePins: [String] = []
  var isTextContent: Bool
  var isRichText: Bool
  var isContentTooLarge: Bool

  init(for item: HistoryItemDecorator) {
    self.item = item
    self.editableTitle = item.item.title
    self.editableContent = LargeTextView.EditorState(text: item.previewText.string)
    self.selectedPin = item.item.pin
    self.isContentTooLarge = item.previewText.isTruncated

    // Content can only be edited safely as plain text.
    self.isTextContent = item.hasPlainText && !item.hasImage && !item.hasFileURLs
    self.isRichText = item.hasRichText && !item.hasImage && !item.hasFileURLs
  }

  var hasWarning: Bool {
    isContentTooLarge || (isRichText && editableContent.hasChanges)
  }

  var uniquePins: [String] {
    HistoryItem.sortedPins(Set(availablePins + [item.item.pin, selectedPin].compactMap { $0 }))
  }

  var hasChangesToApply: Bool {
    let titleChanged = !item.hasImage && editableTitle != item.item.title
    let pinChanged = selectedPin != nil && selectedPin != item.item.pin
    let contentChanged = (isTextContent || isRichText) && editableContent.hasChanges
    return titleChanged || pinChanged || contentChanged
  }

  func refreshAvailablePins() {
    availablePins = AppState.shared.history.availablePins
  }

  func applyChanges() {
    // 自动标题跟随正文变化，保留用户手工改过的标题。
    let regenerateTitle = isTextContent && !item.hasImage && editableTitle == item.item.title &&
      item.item.title == item.item.generateTitle()
    if !item.hasImage && editableTitle != item.item.title {
      item.item.title = editableTitle
      item.title = editableTitle
    }

    if let selectedPin {
      AppState.shared.history.updatePin(item.item, to: selectedPin)
    }

    guard isTextContent || isRichText else { return }
    guard editableContent.hasChanges,
          let data = editableContent.text.data(using: .utf8) else { return }

    let historyItem = item.item
    let stringType = NSPasteboard.PasteboardType.string.rawValue
    historyItem.contents.removeAll { $0.type != stringType }

    if let index = historyItem.contents.firstIndex(where: {
      $0.type == stringType
    }) {
      historyItem.contents[index].value = data
    } else {
      historyItem.contents.append(
        HistoryItemContent(type: stringType, value: data)
      )
    }
    if regenerateTitle {
      editableTitle = historyItem.generateTitle()
      historyItem.title = editableTitle
      item.title = editableTitle
    }
  }
}
