import AppKit.NSEvent
import Defaults
import Sauce

struct KeyShortcut: Identifiable {
  static let numbers: [Key] = [.one, .two, .three, .four, .five, .six, .seven, .eight, .nine]

  static func numberIndex(for event: NSEvent) -> Int? {
    guard event.type == .keyDown, !event.isARepeat,
          event.modifierFlags.intersection([.command, .option, .shift, .control]) == .command,
          let key = Sauce.shared.key(for: Int(event.keyCode)) else { return nil }
    return numbers.firstIndex(of: key)
  }

  static func create(character: String) -> [KeyShortcut] {
    // Pins that got no free key have an empty character: give them no shortcut,
    // so that a key Sauce cannot map does not match them.
    guard let key = Key(character: character, virtualKeyCode: nil) else { return [] }

    return [
      KeyShortcut(key: key),
      KeyShortcut(key: key, modifierFlags: [.option]),
      KeyShortcut(key: key, modifierFlags: [Defaults[.pasteByDefault] ? .command : .option, .shift])
    ]
  }

  let id = UUID()

  var key: Key?
  var modifierFlags: NSEvent.ModifierFlags = [.command]

  var description: String {
    guard let key, let character = Sauce.shared.currentASCIICapableCharacter(
      for: Int(Sauce.shared.keyCode(for: key)),
      modifiers: .cocoa([])
    ) else {
      return ""
    }

    return "\(modifierFlags.description)\(character.capitalized)"
  }

  func isVisible(_ all: [KeyShortcut], _ pressedModifierFlags: NSEvent.ModifierFlags) -> Bool {
    if all.count == 1 {
      return true
    }

    if modifierFlags == [.command], pressedModifierFlags.isEmpty {
      return true
    }

    if modifierFlags == [.command], !pressedModifierFlags.isEmpty,
       !all.contains(where: { $0.id != id && $0.modifierFlags == pressedModifierFlags }) {
      return true
    }

    return modifierFlags == pressedModifierFlags
  }
}
