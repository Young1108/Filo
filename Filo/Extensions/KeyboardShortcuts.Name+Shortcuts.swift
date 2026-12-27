import KeyboardShortcuts

enum FiloShortcuts {
  static let defaultPopup = KeyboardShortcuts.Shortcut(.c, modifiers: [.command, .shift])
}

extension KeyboardShortcuts.Name {
  static let popup = Self("popup", initial: FiloShortcuts.defaultPopup)
  static let pin = Self("pin", initial: Shortcut(.p, modifiers: [.option]))
  static let delete = Self("delete", initial: Shortcut(.delete, modifiers: [.option]))
  static let togglePreview = Self("togglePreview", initial: Shortcut(.space, modifiers: [.control]))
}
