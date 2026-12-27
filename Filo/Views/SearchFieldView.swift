import SwiftUI

struct SearchFieldView: View {
  var placeholder: LocalizedStringKey
  @Binding var query: String
  @FocusState.Binding var focused: Bool
  @Environment(\.scenePhase) private var scenePhase

  @Environment(AppState.self) private var appState

  private func updateComposition(_ notification: Notification) {
    guard let editor = notification.object as? NSTextView,
          editor.window === appState.appDelegate?.panel,
          editor === editor.window?.firstResponder, !appState.isEditingItem else { return }
    appState.popup.search.composing = editor.hasMarkedText()
  }

  var body: some View {
    ZStack {
      RoundedRectangle(cornerRadius: Popup.cornerRadius, style: .continuous)
        .fill(Color.secondary)
        .opacity(0.1)
        .frame(height: 23)

      HStack {
        Image(systemName: "magnifyingglass")
          .frame(width: 11, height: 11)
          .padding(.leading, 5)
          .opacity(0.8)
          .accessibilityHidden(true)

        TextField(placeholder, text: $query)
          .focused($focused)
          .task(id: scenePhase) {
            guard scenePhase == .active else {
              focused = false
              return
            }
            await Task.yield()
            guard !Task.isCancelled, !appState.isEditingItem else { return }
            focused = true
          }
          .onReceive(NotificationCenter.default.publisher(for: NSTextView.didChangeSelectionNotification)) {
            updateComposition($0)
          }
          .onReceive(NotificationCenter.default.publisher(for: NSText.didChangeNotification)) {
            updateComposition($0)
          }
          .onChange(of: focused) {
            if !focused { appState.popup.search.composing = false }
          }
          .disableAutocorrection(true)
          .lineLimit(1)
          .textFieldStyle(.plain)
          .onSubmit {
            appState.select(flags: .currentModifierFlags)
          }

        if !query.isEmpty {
          Button {
            query = ""
          } label: {
            Image(systemName: "xmark.circle.fill")
              .frame(width: 11, height: 11)
              .padding(.trailing, 5)
          }
          .buttonStyle(.plain)
          .opacity(0.9)
          .accessibilityLabel(Text("search_clear_accessibility_label"))
        }
      }
    }
  }
}

#Preview {
  @Previewable @FocusState var focused: Bool
  List {
    SearchFieldView(placeholder: "search_placeholder", query: .constant(""), focused: $focused)
    SearchFieldView(placeholder: "search_placeholder", query: .constant("search"), focused: $focused)
  }
  .frame(width: 300)
  .environment(\.locale, .init(identifier: "en"))
}
