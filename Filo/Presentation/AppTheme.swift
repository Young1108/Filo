import AppKit
import Defaults

enum AppTheme: String, CaseIterable, Identifiable, Defaults.Serializable {
  case system
  case light
  case dark

  var id: Self { self }

  var appearance: NSAppearance? {
    switch self {
    case .system:
      return nil
    case .light:
      return NSAppearance(named: .aqua)
    case .dark:
      return NSAppearance(named: .darkAqua)
    }
  }

  var description: String {
    switch self {
    case .system:
      return NSLocalizedString("ThemeSystem", tableName: "AppearanceSettings", comment: "")
    case .light:
      return NSLocalizedString("ThemeLight", tableName: "AppearanceSettings", comment: "")
    case .dark:
      return NSLocalizedString("ThemeDark", tableName: "AppearanceSettings", comment: "")
    }
  }
}

@MainActor
enum AppAppearance {
  static func apply(_ theme: AppTheme) {
    NSApp.appearance = theme.appearance
  }
}
