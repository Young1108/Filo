import AppKit
import Defaults
import SwiftUI

/// A single large card in the bottom stack. Renders a multi-line preview of the
/// clipboard content, the source application icon and shortcut badges.
struct StackCardView: View {
  @Bindable var item: HistoryItemDecorator
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  @Default(.showHexColorSwatch) private var showHexColorSwatch
  @Default(.showApplicationIconsInStack) private var showApplicationIcons
  @Environment(AppState.self) private var appState
  @Environment(ModifierFlags.self) private var modifierFlags

  @State private var isHovering = false

  private static let timeFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.dateFormat = "HH:mm"
    return formatter
  }()

  private static let dateFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.dateFormat = "MM-dd HH:mm"
    return formatter
  }()

  private var isSelected: Bool { item.isSelected }

  private var shape: RoundedRectangle {
    RoundedRectangle(cornerRadius: StackLayout.cardCornerRadius, style: .continuous)
  }

  private var cardColor: NSColor? {
    guard showHexColorSwatch, !item.hasImage, !item.hasFileURLs else { return nil }
    return ColorImage.nsColor(from: item.title)
  }

  private var detectedURL: URL? {
    guard !item.hasImage, !item.hasFileURLs else { return nil }
    let firstLine = String(item.previewText.string.prefix(2048).prefix { !$0.isNewline })
    let trimmed = firstLine.trimmingCharacters(in: .whitespaces)
    guard let url = URL(string: trimmed),
          let scheme = url.scheme?.lowercased(),
          scheme == "http" || scheme == "https",
          url.host != nil else {
      return nil
    }
    return url
  }

  private func performSelect() {
    if NSEvent.modifierFlags.contains(.command) && appState.multiSelectionEnabled {
      appState.navigator.addToSelection(item: item)
    } else {
      let flags = NSEvent.ModifierFlags.currentModifierFlags
      Task {
        appState.history.select(item, flags: flags)
      }
    }
  }

  var body: some View {
    ZStack(alignment: .topLeading) {
      cardContent
        .padding(.top, StackLayout.cardContentInset)
        .padding(.horizontal, StackLayout.cardContentInset)
        // Reserve the bottom row for the application icon and the date.
        .padding(.bottom, StackLayout.cardFooterHeight)
        .frame(
          width: StackLayout.cardWidth,
          height: StackLayout.cardHeight,
          alignment: .topLeading
        )

      if item.isPinned {
        Image(systemName: "pin.fill")
          .font(.system(size: 10))
          .foregroundStyle(Color.primary.opacity(0.76))
          .padding(.bottom, 10)
          .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
          .accessibilityHidden(true)
      }

      if showApplicationIcons {
        AppImageView(
          appImage: item.applicationImage,
          size: NSSize(
            width: StackLayout.cardAppIconSize,
            height: StackLayout.cardAppIconSize
          )
        )
        .padding(.leading, 8)
        .padding(.bottom, 7)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        .accessibilityHidden(true)
      }

      let copiedAt = item.item.lastCopiedAt
      let formatter = Calendar.current.isDateInToday(copiedAt) ? Self.timeFormatter : Self.dateFormatter
      Group {
        if !item.shortcuts.isEmpty && (item.isPinned ? !modifierFlags.flags.isEmpty : modifierFlags.flags == .command) {
          shortcutsBadge.font(.callout.weight(.medium))
        } else {
          Text(verbatim: formatter.string(from: copiedAt))
            .font(.caption.monospacedDigit())
            .foregroundStyle(Color.primary.opacity(0.76))
            .lineLimit(1)
        }
      }
        .padding(.trailing, 8)
        .padding(.bottom, 7)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        .accessibilityHidden(true)
    }
    .frame(width: StackLayout.cardWidth, height: StackLayout.cardHeight)
    .background {
      shape.fill(.regularMaterial)
    }
    .overlay {
      // Selection wash. Opacity only, so the transition is a plain colour fade.
      shape
        .fill(Color.blue)
        .opacity(isSelected ? 0.055 : 0)
    }
    .overlay {
      shape.strokeBorder(
        Color.primary.opacity(isHovering ? 0.18 : 0.08),
        lineWidth: 1
      )
    }
    .overlay {
      // Selection ring at a constant width. Animating `lineWidth` from 1 to 2
      // changes the border inset on every frame, which is what made the card
      // flicker when the selection moved away.
      shape
        .strokeBorder(Color.blue, lineWidth: 1)
        .opacity(isSelected ? 1 : 0)
    }
    .clipShape(shape)
    .animation(reduceMotion ? nil : .easeOut(duration: 0.1), value: isSelected)
    .onHover { isHovering = $0 }
    .hoverSelectionId(item.id)
    .buttonAction(performSelect)
    .onAppear {
      item.ensureCardImage()
    }
    .onDisappear { item.releaseCardImage() }
    .reportCardFrame(item.id, active: isSelected && appState.bubblePreview.state.isOpen)
    .accessibilityElement(children: .ignore)
    .accessibilityIdentifier("copy-history-item")
    .accessibilityLabel(Text(item.accessibilityLabel))
    .accessibilityAddTraits(isSelected ? .isSelected : [])
    .accessibilityAction(named: Text(item.isPinned ? "history_item_unpin_action" : "history_item_pin_action")) {
      appState.history.togglePin(item)
    }
    .accessibilityAction(named: Text("history_item_delete_action")) {
      appState.history.trash([item])
    }
  }

  @ViewBuilder
  private var cardContent: some View {
    if let image = item.cardImage {
      Image(nsImage: image)
        .resizable()
        .aspectRatio(contentMode: .fit)
        .frame(width: StackLayout.cardWidth - 2 * StackLayout.cardContentInset,
               height: StackLayout.cardHeight - StackLayout.cardContentInset - StackLayout.cardFooterHeight)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    } else if item.hasImage {
      Image(systemName: "photo")
        .foregroundStyle(Color.primary.opacity(0.76))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    } else if let cardColor {
      HStack(spacing: 8) {
        RoundedRectangle(cornerRadius: 4)
          .fill(Color(nsColor: cardColor))
          .frame(width: 18, height: 18)
        Text(verbatim: item.title).font(.body)
      }
    } else if item.hasFileURLs {
      fileContent
    } else if let url = detectedURL {
      linkContent(url)
    } else {
      textContent
    }
  }

  @ViewBuilder
  private var textContent: some View {
    Group {
      if let match = item.attributedTitle, item.title == item.previewText.string {
        Text(match)
      } else {
        Text(verbatim: item.previewText.string)
      }
    }
    .font(.body)
    .lineSpacing(2)
    .lineLimit(StackLayout.cardTextLineLimit)
    .truncationMode(.tail)
    .frame(maxWidth: .infinity, alignment: .topLeading)
  }

  @ViewBuilder
  private var fileContent: some View {
    let urls = item.item.fileURLs
    VStack(alignment: .leading, spacing: 6) {
      Image(systemName: "doc")
        .font(.system(size: 22))
        .foregroundStyle(Color.primary.opacity(0.76))

      Text(verbatim: urls.first?.lastPathComponent ?? "")
        .font(.system(size: 12))
        .lineLimit(3)
        .truncationMode(.middle)

      if urls.count > 1 {
        Text("+\(urls.count - 1)")
          .font(.system(size: 11))
          .foregroundStyle(Color.primary.opacity(0.76))
      }

      Spacer(minLength: 0)
    }
  }

  @ViewBuilder
  private func linkContent(_ url: URL) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      Text(verbatim: url.host ?? url.absoluteString)
        .font(.system(size: 12, weight: .medium))
        .lineLimit(1)
        .truncationMode(.tail)

      Text(verbatim: url.path.isEmpty ? url.absoluteString : url.path)
        .font(.system(size: 11))
        .foregroundStyle(Color.primary.opacity(0.76))
        .lineLimit(3)
        .truncationMode(.middle)

      Spacer(minLength: 0)
    }
  }

  @ViewBuilder
  private var shortcutsBadge: some View {
    ZStack(alignment: .trailing) {
      ForEach(item.shortcuts) { shortcut in
        let visible = shortcut.isVisible(item.shortcuts, modifierFlags.flags)
        KeyboardShortcutView(shortcut: shortcut)
          .opacity(visible ? 1 : 0)
          .frame(width: visible ? nil : 0)
      }
    }
    .accessibilityHidden(true)
  }
}
