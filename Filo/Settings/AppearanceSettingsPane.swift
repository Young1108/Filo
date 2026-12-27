import AppKit
import SwiftUI
import Defaults

struct AppearanceSettingsPane: View {
  @Default(.theme) private var theme
  @Default(.popupPosition) private var popupAt
  @Default(.layoutMode) private var layoutMode
  @Default(.popupScreen) private var popupScreen
  @Default(.pinTo) private var pinTo
  @Default(.imageMaxHeight) private var imageHeight
  @Default(.openPreviewAutomatically) private var openPreviewAutomatically
  @Default(.previewDelay) private var previewDelay
  @Default(.highlightMatch) private var highlightMatch
  @Default(.menuIcon) private var menuIcon
  @Default(.showInStatusBar) private var showInStatusBar
  @Default(.showSearch) private var showSearch
  @Default(.searchVisibility) private var searchVisibility
  @Default(.showApplicationIconsInStack) private var stackIcons
  @Default(.windowPosition) private var windowPosition
  @Default(.showApplicationIcons) private var showApplicationIcons

  @State private var screens = NSScreen.screens

  private let imageHeightFormatter: NumberFormatter = {
    let formatter = NumberFormatter()
    formatter.minimum = 1
    formatter.maximum = 200
    return formatter
  }()

  private let previewDelayFormatter: NumberFormatter = {
    let formatter = NumberFormatter()
    formatter.minimum = 200
    formatter.maximum = 100_000
    return formatter
  }()

  var body: some View {
    VStack(alignment: .leading, spacing: 5) {
      row("Theme") {
        Picker("", selection: $theme) {
          ForEach(AppTheme.allCases) { theme in
            Text(theme.description)
          }
        }
        .labelsHidden()
        .pickerStyle(.segmented)
        .fixedSize()
        .accessibilityLabel(Text("Theme", tableName: "AppearanceSettings"))
        .onChange(of: theme) { _, theme in
          AppAppearance.apply(theme)
        }
      }

      row("LayoutMode") {
        Picker("", selection: $layoutMode) {
          ForEach(LayoutMode.allCases) { mode in
            Text(mode.description)
          }
        }
        .labelsHidden()
        .pickerStyle(.segmented)
        .fixedSize()
        .onChange(of: layoutMode) { _, mode in
          if mode == .list { popupAt = .cursor }
        }
        .accessibilityLabel(Text("LayoutMode", tableName: "AppearanceSettings"))
      }

      row("PopupAt") {
        if layoutMode == .stack {
          Picker("PopupAt", selection: .constant(0)) {
            Text("PopupAtScreenBottom", tableName: "AppearanceSettings").tag(0)
          }
          .labelsHidden().frame(width: 141, alignment: .leading).disabled(true)
          .accessibilityLabel(Text("PopupAt", tableName: "AppearanceSettings"))
        } else {
          HStack {
            Picker("", selection: $popupAt) {
              ForEach(PopupPosition.allCases) { position in
                if position == .center || position == .lastPosition, screens.count > 1 {
                  screenPicker(for: position)
                } else {
                  Text(position.description)
                }
              }
            }
            .labelsHidden()
            .frame(width: 141, alignment: .leading)
            .help(Text("PopupAtTooltip", tableName: "AppearanceSettings"))
            .accessibilityLabel(Text("PopupAt", tableName: "AppearanceSettings"))

            if popupAt == .lastPosition {
              Button {
                _windowPosition.reset()
              } label: {
                Image(systemName: "arrow.uturn.backward.circle.fill")
                  .imageScale(.large)
              }
              .buttonStyle(.borderless)
              .help(Text("PopupAtLastLocationReset", tableName: "AppearanceSettings"))
              .disabled(windowPosition == _windowPosition.defaultValue)
            }
          }
        }
      }

      row("PinTo") {
        Picker("", selection: $pinTo) {
          if layoutMode == .stack {
            Text("pin_left").tag(PinsPosition.top)
            Text("pin_right").tag(PinsPosition.bottom)
          } else {
            ForEach(PinsPosition.allCases) { position in
              Text(position.description)
            }
          }
        }
        .labelsHidden()
        .frame(width: 141, alignment: .leading)
        .help(Text(layoutMode == .stack ? "pin_horizontal_hint" : "PinToTooltip", tableName: "AppearanceSettings"))
        .accessibilityLabel(Text("PinTo", tableName: "AppearanceSettings"))
      }

      row("ImageHeight") {
        HStack {
          TextField("", value: $imageHeight, formatter: imageHeightFormatter)
            .frame(width: 120)
            .help(Text("ImageHeightTooltip", tableName: "AppearanceSettings"))
            .accessibilityLabel(Text("ImageHeight", tableName: "AppearanceSettings"))
          Stepper("", value: $imageHeight, in: 1...200)
            .labelsHidden()
            .accessibilityLabel(Text("ImageHeight", tableName: "AppearanceSettings"))
        }
      }

      row(nil) {
        Defaults.Toggle(key: .openPreviewAutomatically) {
          Text("OpenPreviewAutomatically", tableName: "AppearanceSettings")
        }
        .disabled(layoutMode == .stack)
      }

      row("PreviewDelay") {
        HStack {
          TextField("", value: $previewDelay, formatter: previewDelayFormatter)
            .frame(width: 120)
            .help(Text("PreviewDelayTooltip", tableName: "AppearanceSettings"))
            .accessibilityLabel(Text("PreviewDelay", tableName: "AppearanceSettings"))
          Stepper("", value: $previewDelay, in: 200...100_000)
            .labelsHidden()
            .accessibilityLabel(Text("PreviewDelay", tableName: "AppearanceSettings"))
        }
        .disabled(layoutMode == .stack || !openPreviewAutomatically)
      }

      row("HighlightMatches") {
        Picker("", selection: $highlightMatch) {
          ForEach(HighlightMatch.allCases) { match in
            Text(match.description)
          }
        }
        .labelsHidden()
        .frame(width: 141, alignment: .leading)
        .help(Text("HighlightMatchesTooltip", tableName: "AppearanceSettings"))
        .accessibilityLabel(Text("HighlightMatches", tableName: "AppearanceSettings"))
      }

      Divider().padding(.vertical, 8)
      VStack(alignment: .leading, spacing: 8) {
        Defaults.Toggle(key: .showSpecialSymbols) {
          Text("ShowSpecialSymbols", tableName: "AppearanceSettings")
        }
        .help(Text("ShowSpecialSymbolsTooltip", tableName: "AppearanceSettings"))

        HStack {
          Defaults.Toggle(key: .showInStatusBar) {
            Text("ShowMenuIcon", tableName: "AppearanceSettings")
          }

          Picker("", selection: $menuIcon) {
            ForEach(MenuIcon.allCases) { icon in
              Image(nsImage: icon.image)
            }
          }
          .labelsHidden()
          .scaledToFit()
          .disabled(!showInStatusBar)
          .controlSize(.small)
          .accessibilityLabel(Text("ShowMenuIcon", tableName: "AppearanceSettings"))
        }

        Defaults.Toggle(key: .showRecentCopyInMenuBar) {
          Text("ShowRecentCopyInMenuBar", tableName: "AppearanceSettings")
        }
        .disabled(!showInStatusBar)
        Toggle(isOn: layoutMode == .stack ? $stackIcons : $showApplicationIcons) {
          Text("ShowApplicationIcons", tableName: "AppearanceSettings")
        }
        Defaults.Toggle(key: .showHexColorSwatch) {
          Text("ShowHexColorSwatch", tableName: "AppearanceSettings")
        }
        .help(Text("ShowHexColorSwatchTooltip", tableName: "AppearanceSettings"))

        VStack(alignment: .leading, spacing: 8) {
          HStack {
            Defaults.Toggle(key: .showSearch) {
              Text("ShowSearchField", tableName: "AppearanceSettings")
            }

            Picker("", selection: $searchVisibility) {
              ForEach(SearchVisibility.allCases) { type in
                Text(type.description)
              }
            }
            .labelsHidden()
            .scaledToFit()
            .disabled(!showSearch)
            .controlSize(.small)
            .accessibilityLabel(Text("ShowSearchField", tableName: "AppearanceSettings"))
          }
          Defaults.Toggle(key: .showTitle) {
            Text("ShowTitleBeforeSearchField", tableName: "AppearanceSettings")
          }
          .disabled(!showSearch)
          Defaults.Toggle(key: .showFooter) {
            Text("ShowFooter", tableName: "AppearanceSettings")
          }
          .help(Text("OpenPreferencesWarning", tableName: "AppearanceSettings"))
        }
        .disabled(layoutMode == .stack)
      }
      .padding(.leading, 112)
    }
    .padding(.horizontal, 26).padding(.vertical, 20)
    .frame(width: 542)
    .frame(minHeight: 520)
    .tint(.blue)
    .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in
      screens = NSScreen.screens
    }
  }

  private func row<Content: View>(_ key: LocalizedStringKey?,
                                  @ViewBuilder content: () -> Content) -> some View {
    HStack(spacing: 12) {
      Text(key ?? "", tableName: "AppearanceSettings")
        .frame(width: 100, alignment: .trailing)
      content()
      Spacer(minLength: 0)
    }
    .frame(height: 26)
  }

  @ViewBuilder
  private func screenPicker(for position: PopupPosition) -> some View {
    let screenBinding: Binding<Int> = Binding {
      return popupScreen
    } set: {
      popupScreen = $0
      popupAt = position
    }

    Picker(selection: screenBinding) {
      Text(labelForScreen(index: 0))
        .tag(0)

      ForEach(screens.indices, id: \.self) { index in
        Text(labelForScreen(index: index + 1))
          .tag(index + 1)
      }
    } label: {
      if popupAt == position {
        Text("\(position.description) (\(labelForScreen(index: popupScreen)))")
      } else {
        Text(position.description)
      }
    }
  }

  private func labelForScreen(index screenIndex: Int) -> String {
    switch screenIndex {
    case 0:
      return String(localized: "ActiveScreen", table: "AppearanceSettings")
    case _:
      guard screens.indices.contains(screenIndex - 1) else { return labelForScreen(index: 0) }
      return screens[screenIndex - 1].localizedName
    }
  }
}

#Preview {
  AppearanceSettingsPane()
    .environment(\.locale, .init(identifier: "en"))
}
