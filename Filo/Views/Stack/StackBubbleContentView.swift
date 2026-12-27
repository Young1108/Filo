import AppKit
import SwiftUI

/// Bubble body: action toolbar plus the content. Text content is editable in
/// place; images and files keep the read-only preview.
struct StackBubbleContentView: View {
  let item: HistoryItemDecorator
  /// Incremented by the parent to move keyboard focus into the editor.
  let focusRequest: Int

  @Environment(AppState.self) private var appState
  @State private var model: ItemEditorModel?

  private var isTextEditable: Bool {
    (item.hasPlainText || item.hasRichText) && !item.hasImage && !item.hasFileURLs
  }

  var body: some View {
    VStack(spacing: 0) {
      toolbar

      Rectangle()
        .fill(Color.primary.opacity(0.07))
        .frame(height: 1)
        .padding(.horizontal, 12)

      Group {
        if isTextEditable, let model {
          StackBubbleEditorView(
            model: model,
            onSave: save,
            onCancel: cancelEditing,
            onBeginEditing: { appState.isEditingItem = true },
            onEndEditing: { appState.isEditingItem = false }
          )
        } else if item.hasImage {
          StackBubbleImagePreviewView(item: item)
        } else {
          PreviewItemView(item: item)
            .font(.system(size: 11))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
      }
      .padding(12)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .clipped()
    }
    .onAppear {
      model = ItemEditorModel(for: item)
    }
    .onChange(of: item.id) {
      saveIfNeeded()
      model = ItemEditorModel(for: item)
      appState.isEditingItem = false
    }
    .onChange(of: focusRequest) {
      beginEditing()
    }
    .onDisappear {
      saveIfNeeded()
    }
  }

  @ViewBuilder
  private var toolbar: some View {
    HStack(spacing: 8) {
      if let application = item.application {
        AppImageView(
          appImage: item.applicationImage,
          size: NSSize(width: 18, height: 18)
        )
        Text(application)
          .font(.system(size: 12, weight: .medium))
          .foregroundStyle(.primary)
          .lineLimit(1)
      }

      Spacer(minLength: 8)

      HStack(spacing: 6) {
        toolbarButton {
          withAnimation {
            appState.togglePin()
          }
        } label: {
          Image(systemName: item.isPinned ? "pin.slash.fill" : "pin")
            .foregroundStyle(item.isPinned ? Color.accentColor : Color.secondary)
        }
        .help(Text(item.isPinned ? "UnpinKey" : "PinKey", tableName: "PreviewItemView"))
        .accessibilityIdentifier("stack-bubble-pin")

        if isTextEditable {
          toolbarButton(action: beginEditing) {
            Image(systemName: "square.and.pencil")
              .foregroundStyle(.secondary)
          }
          .help(Text("EditItem", tableName: "PreviewItemView"))
          .accessibilityIdentifier("stack-bubble-edit")
        }

        toolbarButton {
          appState.deleteSelection()
        } label: {
          Image(systemName: "trash")
            .foregroundStyle(.red.opacity(0.78))
        }
        .help(Text("DeleteKey", tableName: "PreviewItemView"))
        .accessibilityIdentifier("stack-bubble-delete")
      }
    }
    .padding(.horizontal, 12)
    .frame(height: 40)
  }

  @ViewBuilder
  private func toolbarButton<Label: View>(
    action: @escaping () -> Void,
    @ViewBuilder label: () -> Label
  ) -> some View {
    Button(action: action) {
      label()
        .font(.system(size: 12, weight: .medium))
        .frame(width: 27, height: 27)
        .background {
          RoundedRectangle(cornerRadius: 7, style: .continuous)
            .fill(Color.primary.opacity(0.055))
        }
        .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
    }
    .buttonStyle(.plain)
  }

  /// Moves keyboard focus into the text view. The view only exists after the
  /// first layout pass, so focus it on the next run loop turn.
  private func beginEditing() {
    guard isTextEditable, let model else { return }
    appState.isEditingItem = true
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
      model.editableContent.focus()
    }
  }

  private func save() {
    guard let model else { return }
    model.applyChanges()
    appState.history.refreshSearchResults()
  }

  /// Applies pending edits when the bubble closes or the selection moves on,
  /// so typed changes are never silently dropped.
  private func saveIfNeeded() {
    guard let model, model.hasChangesToApply else { return }
    model.applyChanges()
    appState.history.refreshSearchResults()
  }

  /// Discards the current edits and closes the bubble.
  private func cancelEditing() {
    model = ItemEditorModel(for: item)
    appState.isEditingItem = false
    appState.bubblePreview.close()
  }
}
