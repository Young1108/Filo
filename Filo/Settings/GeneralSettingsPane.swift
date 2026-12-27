import SwiftUI
import Defaults
import KeyboardShortcuts
import LaunchAtLogin

struct GeneralSettingsPane: View {
  @Default(.searchMode) private var searchMode
  @Default(.pasteByDefault) private var paste
  @Default(.removeFormattingByDefault) private var plainText
  @Default(.showInStatusBar) private var showIcon

  private var notificationsURL: URL? {
    URL(string: "x-apple.systempreferences:com.apple.preference.notifications?id=\(Bundle.main.bundleIdentifier ?? "")")
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 15) {
      HStack(spacing: 10) {
        Image(nsImage: NSApp.applicationIconImage)
          .resizable().frame(width: 48, height: 48).accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 2) {
          Text(verbatim: "Filo").font(.title2.bold())
          Text(verbatim: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
            .font(.callout).foregroundStyle(.secondary)
        }
        Spacer()
        Button("guide_open") { WelcomeWindow.shared.show() }
      }

      HStack(spacing: 24) {
        LaunchAtLogin.Toggle { Text("LaunchAtLogin", tableName: "GeneralSettings") }
          .frame(maxWidth: .infinity, alignment: .leading)
        Toggle(isOn: $showIcon) { Text("ShowMenuIcon", tableName: "AppearanceSettings") }
          .frame(maxWidth: .infinity, alignment: .leading)
      }
      .toggleStyle(.switch).controlSize(.small)
      Divider()

      Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 12) {
        GridRow {
          shortcut("Open", tooltip: "OpenTooltip", name: .popup)
          shortcut("ShowPreview", tooltip: "ShowPreviewTooltip", name: .togglePreview)
        }
        GridRow {
          shortcut("Pin", tooltip: "PinTooltip", name: .pin)
          shortcut("Delete", tooltip: "DeleteTooltip", name: .delete)
        }
      }

      Divider()
      HStack {
        Text("Search", tableName: "GeneralSettings")
        Picker(selection: $searchMode) {
          ForEach(Search.Mode.allCases) { mode in
            Text(mode.description).tag(mode)
          }
        } label: { Text("Search", tableName: "GeneralSettings") }
          .labelsHidden().pickerStyle(.segmented).frame(maxWidth: .infinity)
      }

      HStack(spacing: 24) {
        Toggle(isOn: $paste) { Text("PasteAutomatically", tableName: "GeneralSettings") }
          .frame(maxWidth: .infinity, alignment: .leading)
        Toggle(isOn: $plainText) { Text("PasteWithoutFormatting", tableName: "GeneralSettings") }
          .frame(maxWidth: .infinity, alignment: .leading)
      }
      .toggleStyle(.switch).controlSize(.small)

      HStack(spacing: 16) {
        hint("hint_copy", action: .copy)
        hint("hint_paste", action: .paste)
        hint("hint_plain", action: .pasteWithoutFormatting)
      }
      .font(.callout)

      if let notificationsURL {
        Divider()
        HStack {
          Button { TrashWindow.shared.show() } label: {
            Label("trash_title", systemImage: "trash")
          }.buttonStyle(.link)
          Spacer()
          Link(destination: notificationsURL) {
            Label {
              Text(NSLocalizedString("NotificationsAndSounds", tableName: "GeneralSettings", comment: "")
                .replacingOccurrences(of: "􀱁", with: "").trimmingCharacters(in: .whitespaces))
            } icon: {
              Image(systemName: "arrow.up.forward.square")
            }
          }
        }.font(.callout)
      }
    }
    .padding(.horizontal, 26).padding(.vertical, 20)
    .frame(width: 542)
    .tint(.blue)
  }

  private func shortcut(_ title: LocalizedStringKey, tooltip: LocalizedStringKey,
                        name: KeyboardShortcuts.Name) -> some View {
    HStack {
      Text(title, tableName: "GeneralSettings")
      Spacer(minLength: 4)
      KeyboardShortcuts.Recorder(for: name, onChange: { shortcut in
        guard name == .popup else { return }
        if shortcut == nil {
          AppState.shared.popup.deinitEventsMonitor()
        } else {
          AppState.shared.popup.initEventsMonitor()
        }
      })
      .frame(width: 134)
      .help(Text(tooltip, tableName: "GeneralSettings"))
      .accessibilityLabel(Text(title, tableName: "GeneralSettings"))
    }
  }

  private func hint(_ title: LocalizedStringKey, action: HistoryItemAction) -> some View {
    HStack(spacing: 6) {
      Text(verbatim: action.modifierFlags.description)
        .fontWeight(.medium)
        .padding(.horizontal, 6).padding(.vertical, 2)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 5))
      Text(title)
    }
  }
}
