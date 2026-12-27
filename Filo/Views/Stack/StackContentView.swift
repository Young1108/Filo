import AppKit
import SwiftUI

extension Notification.Name {
  /// Posted by the popup key monitor when ⌘E is pressed in stack layout.
  static let stackRequestEditItem = Notification.Name("com.young1108.Filo.stackRequestEditItem")
  /// Posted by the popup key monitor when space is pressed in stack layout.
  static let stackTogglePreview = Notification.Name("com.young1108.Filo.stackTogglePreview")
}

/// Root view of the bottom card stack layout.
struct StackContentView: View {
  @Binding var searchQuery: String
  @FocusState.Binding var searchFocused: Bool

  @Environment(AppState.self) private var appState
  @Environment(ModifierFlags.self) private var modifierFlags
  @Environment(\.scenePhase) private var scenePhase

  @State private var cardFrames: [UUID: CGRect] = [:]
  @State private var focusRequest = 0

  private var leadItem: HistoryItemDecorator? {
    appState.navigator.leadHistoryItem
  }

  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    GeometryReader { geo in
      ZStack(alignment: .bottom) {
        // Transparent area above the strip: clicking it closes the popup.
        Color.clear
          .contentShape(Rectangle())
          .onTapGesture {
            appState.popup.close()
          }

        if let leadItem, appState.bubblePreview.state.isOpen {
          StackBubbleView(
            item: leadItem,
            cardFrame: cardFrames[leadItem.id],
            panelSize: geo.size,
            headerHeight: searchQuery.isEmpty ? 0 : StackLayout.headerRowHeight + StackLayout.headerToCardsSpacing,
            focusRequest: focusRequest
          )
          .zIndex(1)
        }

        StackStripView(searchQuery: $searchQuery, searchFocused: $searchFocused)
          .frame(maxWidth: .infinity)
      }
      .frame(width: geo.size.width, height: geo.size.height, alignment: .bottom)
      .coordinateSpace(name: stackPanelCoordinateSpace)
      .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: appState.bubblePreview.state.isOpen)
    }
    .onPreferenceChange(CardFramePreference.self) { frames in
      cardFrames = frames
    }
    .onMouseMove {
      appState.navigator.isKeyboardNavigating = false
    }
    .onReceive(NotificationCenter.default.publisher(for: .stackTogglePreview)) { _ in
      guard leadItem != nil else { return }
      appState.bubblePreview.togglePreview()
    }
    .onReceive(NotificationCenter.default.publisher(for: .stackRequestEditItem)) { _ in
      guard leadItem != nil else { return }
      appState.bubblePreview.state = .open
      focusRequest += 1
    }
    .onChange(of: scenePhase) {
      if scenePhase == .active {
        // Defense in depth: a stale query must never survive into a new open,
        // even if the panel was dismissed through a path that skipped reset().
        searchQuery = ""
        searchFocused = true
        appState.navigator.isKeyboardNavigating = true
        appState.navigator.select(item: appState.history.firstUnpinnedItem ?? appState.history.firstPinnedItem)
      } else {
        searchFocused = false
        appState.bubblePreview.close()
        modifierFlags.flags = []
        appState.navigator.isKeyboardNavigating = true
      }
    }
  }
}
