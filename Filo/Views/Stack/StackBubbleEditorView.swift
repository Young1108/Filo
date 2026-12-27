import AppKit
import SwiftUI

/// Inline editor shown inside the preview bubble. The text view is editable
/// right away, so the content can be selected with the caret and edited in
/// place. Shares its save logic with the sheet editor through `ItemEditorModel`.
struct StackBubbleEditorView: View {
  let model: ItemEditorModel
  let onSave: () -> Void
  let onCancel: () -> Void
  let onBeginEditing: () -> Void
  let onEndEditing: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      content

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
        .font(.caption)
        .controlSize(.small)
      }

      HStack(spacing: 8) {
        Text("StackBubbleEditHint", tableName: "AppearanceSettings")
          .font(.caption)
          .foregroundStyle(Color.primary.opacity(0.82))

        Spacer(minLength: 8)

        Button(Self.appKitString("Cancel"), role: .cancel, action: onCancel)
          .buttonStyle(.plain)
          .font(.system(size: 11, weight: .medium))
          .foregroundStyle(.secondary)
          .padding(.horizontal, 11)
          .padding(.vertical, 5)
          .background {
            Capsule().fill(Color.primary.opacity(0.055))
          }
          .contentShape(Capsule())
          .keyboardShortcut(.cancelAction)

        Button("stack_save", action: onSave)
          .buttonStyle(.plain)
          .font(.system(size: 11, weight: .semibold))
          .foregroundStyle(model.hasChangesToApply ? Color.white : Color.secondary)
          .padding(.horizontal, 12)
          .padding(.vertical, 5)
          .background {
            Capsule().fill(Color.accentColor.opacity(model.hasChangesToApply ? 0.9 : 0.12))
          }
          .contentShape(Capsule())
          .keyboardShortcut(.return, modifiers: .command)
          .disabled(!model.hasChangesToApply)
      }
    }
    .onAppear {
      model.refreshAvailablePins()
    }
  }

  @ViewBuilder
  private var content: some View {
    LargeTextView(
      editorState: model.editableContent,
      isEditable: !model.isContentTooLarge,
      accessibilityLabel: NSLocalizedString("Content", tableName: "PinsSettings", comment: ""),
      onCancel: onCancel,
      onBeginEditing: onBeginEditing,
      onEndEditing: onEndEditing
    )
    .disabled(model.isContentTooLarge)
    .padding(.horizontal, 12)
    .padding(.vertical, 10)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background {
      RoundedRectangle(cornerRadius: 10, style: .continuous)
        .fill(Color.white.opacity(0.46))
    }
    .overlay {
      RoundedRectangle(cornerRadius: 10, style: .continuous)
        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
    }
    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
  }

  private static func appKitString(_ key: String) -> String {
    guard let bundle = Bundle(identifier: "com.apple.AppKit") else {
      return key
    }

    return NSLocalizedString(key, bundle: bundle, value: key, comment: "")
  }
}
