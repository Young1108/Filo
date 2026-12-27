import SwiftUI

/// Name of the coordinate space used to position the preview bubble.
let stackPanelCoordinateSpace = "stackPanel"

/// Reports card frames in the stack panel coordinate space so the preview
/// bubble can be positioned above the selected card.
struct CardFramePreference: PreferenceKey {
  static var defaultValue: [UUID: CGRect] = [:]

  static func reduce(value: inout [UUID: CGRect], nextValue: () -> [UUID: CGRect]) {
    value.merge(nextValue()) { _, new in new }
  }
}

extension View {
  func reportCardFrame(_ id: UUID, active: Bool) -> some View {
    background {
      if active {
        GeometryReader { geo in
          Color.clear.preference(
            key: CardFramePreference.self,
            value: [id: geo.frame(in: .named(stackPanelCoordinateSpace))]
          )
        }
      }
    }
  }
}
