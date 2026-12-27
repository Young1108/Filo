import AppKit

@MainActor
enum Accessibility {
  static var allowed: Bool { AXIsProcessTrusted() }

  static func check() -> Bool {
    guard !allowed else { return true }
    if !AppDelegate.isTesting {
      Task { @MainActor in WelcomeWindow.shared.show(permissions: true) }
    }
    return false
  }

  static func openSettings() -> Bool {
    guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
    else { return false }
    return NSWorkspace.shared.open(url)
  }

  static func dragItem() -> NSItemProvider {
    NSItemProvider(object: Bundle.main.bundleURL as NSURL)
  }
}
