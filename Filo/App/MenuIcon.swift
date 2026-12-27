import AppKit
import Defaults

enum MenuIcon: String, CaseIterable, Identifiable, Defaults.Serializable {
  case filo
  case clipboard
  case scissors
  case paperclip

  var id: Self { self }

  var image: NSImage {
    switch self {
    case .filo:
      let image = (NSImage(named: .filoStatusBar)?.copy() as? NSImage)
        ?? NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: "Filo")!
      image.size = NSSize(width: 17, height: 17)
      image.isTemplate = true
      return image
    case .clipboard:
      return NSImage(named: .clipboard)!
    case .scissors:
      return NSImage(named: .scissors)!
    case .paperclip:
      return NSImage(named: .paperclip)!
    }
  }
}
