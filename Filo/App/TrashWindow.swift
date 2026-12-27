import SwiftUI

@MainActor
final class TrashWindow: NSObject, NSWindowDelegate {
  static let shared = TrashWindow()
  private var window: NSWindow?

  func show() {
    AppState.shared.popup.close()
    History.shared.purgeExpired()
    if window == nil {
      let panel = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 510, height: 400),
                           styleMask: [.titled, .closable, .resizable, .miniaturizable],
                           backing: .buffered, defer: false)
      panel.title = NSLocalizedString("trash_title", comment: "")
      panel.isReleasedWhenClosed = false
      panel.delegate = self
      panel.contentView = NSHostingView(rootView: TrashView())
      panel.contentMinSize = NSSize(width: 400, height: 260)
      panel.center()
      window = panel
    }
    NSApp.activate(ignoringOtherApps: true)
    window?.makeKeyAndOrderFront(nil)
  }

  func windowWillClose(_ notification: Notification) { window = nil }
}

struct TrashView: View {
  let history = History.shared

  var body: some View {
    VStack(spacing: 0) {
      Label("trash_hint", systemImage: "clock")
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
      Divider()
      if history.trashItems.isEmpty {
        ContentUnavailableView("trash_empty", systemImage: "trash")
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        List(history.trashItems) { item in
          HStack(spacing: 12) {
            Image(systemName: item.hasImageContent ? "photo" : "doc.text")
              .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 4) {
              if item.title.isEmpty {
                Text(item.hasImageContent ? "trash_image" : "trash_content")
              } else {
                Text(verbatim: String(item.title.prefix(160))).lineLimit(2)
              }
              if let date = item.deletedAt {
                HStack(spacing: 4) {
                  Text("trash_until")
                  Text(date.addingTimeInterval(History.retention), style: .time)
                }.font(.caption).foregroundStyle(.secondary)
              }
            }
            Spacer()
            Button("trash_restore") { history.restore(item) }
              .buttonStyle(.bordered)
          }.padding(.vertical, 6)
        }
        .listStyle(.inset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
      }
    }
    .frame(minWidth: 400, minHeight: 260, alignment: .top)
  }
}
