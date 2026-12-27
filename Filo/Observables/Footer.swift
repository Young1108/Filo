import Defaults
import SwiftUI

@Observable
class Footer: ItemsContainer {
  var items: [FooterItem] = []

  var selectedItem: FooterItem? {
    willSet {
      selectedItem?.isSelected = false
      newValue?.isSelected = true
    }
  }

  var suppressClearAlert = Binding<Bool>(
    get: { Defaults[.suppressClearAlert] },
    set: { Defaults[.suppressClearAlert] = $0 }
  )

  private var showFooter: Bool {
    return Defaults[.showFooter]
  }
  var containerVisible: Bool {
    return showFooter
  }

  init() { // swiftlint:disable:this function_body_length
    items = [
      FooterItem(
        title: "clear",
        shortcuts: [KeyShortcut(key: .delete, modifierFlags: [.command, .option])],
        help: "clear_tooltip"
      ) {
        AppState.shared.footer.clearCurrent()
      },
      FooterItem(
        title: "clear_all",
        shortcuts: [KeyShortcut(key: .delete, modifierFlags: [.command, .option, .shift])],
        help: "clear_all_tooltip",
        confirmation: .init(
          message: "clear_alert_message",
          comment: "clear_alert_comment",
          confirm: "clear_alert_confirm",
          cancel: "clear_alert_cancel"
        ),
        suppressConfirmation: suppressClearAlert
      ) {
        Task { @MainActor in
          AppState.shared.history.trashAll()
        }
      },
      FooterItem(title: "trash_title") {
        TrashWindow.shared.show()
      },
      FooterItem(
        title: "preferences",
        shortcuts: [KeyShortcut(key: .comma)]
      ) {
        Task { @MainActor in
          AppState.shared.openPreferences()
        }
      },
      FooterItem(
        title: "about",
        help: "about_tooltip"
      ) {
        AppState.shared.openAbout()
      },
      FooterItem(
        title: "quit",
        shortcuts: [KeyShortcut(key: .q)],
        help: "quit_tooltip"
      ) {
        AppState.shared.quit()
      }
    ]
  }
}

extension Footer {
  var currentItem: HistoryItemDecorator? {
    let state = AppState.shared
    if !state.popup.isClosed(),
       let target = state.navigator.leadHistoryItem ?? state.navigator.lastHighlighted,
       state.history.items.contains(target) { return target }
    return state.history.firstUnpinnedItem ?? state.history.firstPinnedItem
  }

  func clearCurrent() {
    if let target = currentItem { History.shared.trash([target]) }
  }

  func makeStatusMenu() -> NSMenu {
    let menu = NSMenu()
    menu.autoenablesItems = false
    menu.appearance = Defaults[.theme].appearance
    let statusItemTitles = ["trash_title", "preferences", "about", "quit"]
    for title in statusItemTitles {
      let entry = NSMenuItem(title: NSLocalizedString(title, comment: ""),
                             action: #selector(runMenuItem(_:)), keyEquivalent: "")
      entry.target = self
      entry.representedObject = items.first { $0.title == title }
      menu.addItem(entry)
    }
    return menu
  }

  func showStatusMenu(_ button: NSStatusBarButton) {
    let menu = makeStatusMenu()
    menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.minY), in: button)
  }

  @objc private func runMenuItem(_ sender: NSMenuItem) {
    if let entry = sender.representedObject as? HistoryItemDecorator {
      History.shared.trash([entry])
      return
    }
    guard let item = sender.representedObject as? FooterItem else { return }
    perform(item)
  }

  func perform(_ item: FooterItem) {
    if item.confirmation != nil && !Defaults[.suppressClearAlert] {
      let alert = NSAlert()
      alert.messageText = NSLocalizedString("clear_alert_message", comment: "")
      alert.informativeText = NSLocalizedString("trash_hint", comment: "")
      alert.addButton(withTitle: NSLocalizedString("clear_all", comment: ""))
      alert.addButton(withTitle: NSLocalizedString("clear_alert_cancel", comment: ""))
      guard alert.runModal() == .alertFirstButtonReturn else { return }
    }
    item.action()
  }
}
