import AppKit
import SwiftUI

struct ItemEditorView: View {
  @Environment(AppState.self) private var appState
  @Environment(\.dismiss) private var dismiss

  let item: HistoryItemDecorator

  @State private var model: ItemEditorModel

  private enum Field: Hashable {
    case title
    case pin
  }

  @FocusState private var focusedField: Field?

  init(for item: HistoryItemDecorator) {
    self.item = item
    self._model = State(initialValue: ItemEditorModel(for: item))
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      VStack(alignment: .leading, spacing: 10) {
        HStack(alignment: .firstTextBaseline) {
          Text("Alias", tableName: "PinsSettings")
            .frame(width: 80, alignment: .leading)

          TextField("", text: $model.editableTitle)
            .accessibilityLabel(Text("Alias", tableName: "PinsSettings"))
            .disabled(item.hasImage)
            .focused($focusedField, equals: .title)
            .onSubmit(saveChanges)
        }

        if item.isPinned {
          HStack(alignment: .firstTextBaseline) {
            Text("Key", tableName: "PinsSettings")
              .frame(width: 80, alignment: .leading)

            Picker("", selection: $model.selectedPin) {
              ForEach(model.uniquePins, id: \.self) { pin in
                Text(pin).tag(pin as String?)
              }
            }
            .labelsHidden()
            .accessibilityLabel(Text("Key", tableName: "PinsSettings"))
            .focused($focusedField, equals: .pin)
            .frame(maxWidth: 220, alignment: .leading)
          }
        }
      }

      VStack(alignment: .leading, spacing: 8) {
        HStack(spacing: 8) {
          Text("Content", tableName: "PinsSettings")
            .font(.headline)

          if model.hasWarning {
            Label {
              if model.isContentTooLarge {
                Text(NSLocalizedString(
                  "ParagraphsTooLongToEdit",
                  tableName: "PinsSettings",
                  value: "Text contains paragraphs that are too long to edit.",
                  comment: ""
                ))
              } else {
                Text("RichTextEditWarning", tableName: "PinsSettings")
              }
            } icon: {
              Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            }
          }
        }

        contentEditor
      }

      HStack {
        Spacer()
        Button(Self.cancelButtonTitle, role: .cancel) {
          dismiss()
        }
        .keyboardShortcut(.cancelAction)

        Button(Self.doneButtonTitle, action: saveChanges)
          .keyboardShortcut(.return, modifiers: .command)
          .disabled(!model.hasChangesToApply)
      }
    }
    .padding(16)
    .frame(minWidth: 540, minHeight: 360)
    .accessibilityElement(children: .contain)
    .accessibilityLabel(Text("EditItem", tableName: "PreviewItemView"))
    .onAppear {
      model.refreshAvailablePins()
      focusedField = item.hasImage ? .pin : .title
    }
    .onExitCommand { dismiss() }
  }

  private static var cancelButtonTitle: String {
    appKitString("Cancel")
  }

  private static var doneButtonTitle: String {
    appKitString("Done")
  }

  private static func appKitString(_ key: String) -> String {
    guard let bundle = Bundle(identifier: "com.apple.AppKit") else {
      return key
    }

    return NSLocalizedString(key, bundle: bundle, value: key, comment: "")
  }

  @ViewBuilder
  private var contentEditor: some View {
    Group {
      if model.isTextContent || model.isRichText {
        LargeTextView(
          editorState: model.editableContent,
          isEditable: !model.isContentTooLarge,
          accessibilityLabel: NSLocalizedString("Content", tableName: "PinsSettings", comment: ""),
          onCancel: { dismiss() }
        )
          .disabled(model.isContentTooLarge)
          .padding(.horizontal, 8)
          .padding(.vertical, 6)
      } else {
        Text("ContentIsNotText", tableName: "PinsSettings")
          .foregroundStyle(.secondary)
          .frame(
            maxWidth: .infinity,
            maxHeight: .infinity,
            alignment: .topLeading
          )
          .padding(12)
      }
    }
    .frame(maxWidth: .infinity, minHeight: 180)
    .background {
      RoundedRectangle(cornerRadius: 6, style: .continuous)
        .fill(Color(nsColor: .textBackgroundColor))
    }
    .overlay {
      RoundedRectangle(cornerRadius: 6, style: .continuous)
        .stroke(Color(nsColor: .separatorColor), lineWidth: 1)
    }
    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
  }

  private func saveChanges() {
    guard model.hasChangesToApply else { return }
    model.applyChanges()
    dismiss()
  }
}
