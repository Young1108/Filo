import SwiftUI

@main
struct FiloApp: App {
  @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

  var body: some Scene {
    // 只保留 AppDelegate 的状态项，避免隐藏场景占用菜单栏标识。
    SwiftUI.Settings { EmptyView() }
      .commands {
        CommandGroup(replacing: .appSettings) {
          Button("preferences") { AppState.shared.openPreferences() }
            .keyboardShortcut(",", modifiers: .command)
        }
      }
  }
}
