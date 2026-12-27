import SwiftUI
import UniformTypeIdentifiers

private enum PinReorderDrag {
  static let contentType = UTType(exportedAs: "com.young1108.Filo.pin-reorder")
}

/// Pinned cards shown at the leading edge of the stack. They can be reordered
/// by dragging them horizontally.
struct StackPinsView: View {
  @Environment(AppState.self) private var appState

  var items: [HistoryItemDecorator]
  @State private var draggedItems: [HistoryItemDecorator] = []

  private var isDragAndDropEnabled: Bool {
    appState.history.searchQuery.isEmpty
  }

  var body: some View {
    LazyHStack(alignment: .top, spacing: StackLayout.cardSpacing) {
      if isDragAndDropEnabled {
        ForEach(items) { item in
          StackCardView(item: item)
            .draggableItem(item)
        }
        .draggableContainer(
          items: items,
          contentType: PinReorderDrag.contentType,
          dragPreview: { dragged in
            HStack(spacing: StackLayout.cardSpacing) {
              ForEach(dragged) { item in
                StackCardView(item: item)
              }
            }
          },
          selection: Binding(
            get: { appState.navigator.selection },
            set: { appState.navigator.selection = $0 }
          ),
          draggedItems: $draggedItems,
          moveAction: { source, destination in
            withAnimation(.default.speed(2)) {
              appState.history.movePin(from: source, to: destination)
            }
          }
        )
      } else {
        ForEach(items) { item in
          StackCardView(item: item)
        }
      }
    }
    .environment(\.reorderableAxis, .horizontal)
  }
}
