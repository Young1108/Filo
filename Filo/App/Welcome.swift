import SwiftUI
import Carbon.HIToolbox
import KeyboardShortcuts

final class WelcomePanel: NSWindow {
  var practiceKey: ((NSEvent) -> Bool)?

  override func sendEvent(_ event: NSEvent) {
    if event.type == .keyDown,
       practiceKey?(event) == true { return }
    super.sendEvent(event)
  }
}

@MainActor
final class WelcomeWindow: NSObject, NSWindowDelegate {
  static let shared = WelcomeWindow()
  static var completed: Bool { UserDefaults.standard.bool(forKey: "welcomeCompleted") }
  private var window: WelcomePanel?

  func show(permissions: Bool = false) {
    let panel = window ?? WelcomePanel(contentRect: .zero, styleMask: [.titled, .closable, .miniaturizable],
                                   backing: .buffered, defer: false)
    panel.title = "Filo"
    panel.titlebarAppearsTransparent = true
    panel.isReleasedWhenClosed = false
    panel.delegate = self
    panel.isMovableByWindowBackground = false
    panel.level = permissions ? .floating : .normal
    panel.practiceKey = nil
    panel.contentView = NSHostingView(rootView: WelcomeView(permissions: permissions, window: panel, practice: GuidePractice()))
    panel.setContentSize(WelcomeView.size)
    if window == nil { panel.center() }
    window = panel
    NSApp.activate(ignoringOtherApps: true)
    panel.makeKeyAndOrderFront(nil)
  }

  func windowWillClose(_ notification: Notification) {
    UserDefaults.standard.set(true, forKey: "welcomeCompleted")
    window?.practiceKey = nil
    window?.contentView = nil
    window = nil
  }
}

@Observable
final class GuidePractice {
  var query = "" { didSet { picked = nil } }
  var picked: String?
  func choose(_ index: Int) -> Bool {
    let matches = results
    guard matches.indices.contains(index) else { return false }
    picked = matches[index]
    return true
  }

  let examples = ["Filo", "developer.apple.com", "#2563EB"]
  var results: [String] {
    let filter = ClipQuery(query)
    guard filter.kind != .image, filter.kind != .file, !filter.pinnedOnly,
          filter.source == nil, filter.day == nil else { return [] }
    return examples.filter { filter.text.isEmpty || $0.localizedCaseInsensitiveContains(filter.text) }
  }
}

struct WelcomeView: View {
  static let size = NSSize(width: 540, height: 420)
  @State var permissions: Bool
  weak var window: WelcomePanel?
  @FocusState private var searchFocused: Bool
  let practice: GuidePractice
  @State private var trusted = Accessibility.allowed
  @State private var failed = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack(spacing: 14) {
        Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 58, height: 58)
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 5) {
          Text(LocalizedStringKey(permissions ? "guide_permission" : "guide_title"))
            .font(.title.bold())
          Text(LocalizedStringKey(permissions ? "guide_reason" : "guide_privacy")).font(.callout)
        }
      }
      if permissions { permissionPage } else { practicePage }
      Spacer(minLength: 0)
      Divider()
      HStack {
        if permissions {
          Button("guide_back") { changePage(false) }
        } else {
          Button("guide_skip") { window?.close() }.buttonStyle(.link)
        }
        Spacer()
        Text(verbatim: permissions ? "2 / 2" : "1 / 2").foregroundStyle(.secondary).monospacedDigit()
        Spacer()
        Button(LocalizedStringKey(permissions ? (trusted ? "guide_done" : "guide_later") : "guide_next")) {
          if permissions { window?.close() } else { changePage(true) }
        }
        .buttonStyle(.borderedProminent).controlSize(.large)
      }
    }
    .padding(.horizontal, 30).padding(.vertical, 20)
    .frame(width: Self.size.width, height: Self.size.height)
    .background(Color(nsColor: .windowBackgroundColor))
    .tint(.blue)
    .onAppear { window?.practiceKey = handlePracticeKey }
    .task(id: permissions) {
      searchFocused = !permissions
      guard permissions else { return }
      // 仅在授权页可见时检查，不在后台常驻轮询。
      while !Task.isCancelled {
        trusted = Accessibility.allowed
        do { try await Task.sleep(for: .seconds(1)) } catch { break }
      }
    }
  }

  private func changePage(_ next: Bool) {
    window?.level = next ? .floating : .normal
    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.15)) { permissions = next }
  }

  private func handlePracticeKey(_ event: NSEvent) -> Bool {
    guard !permissions, window?.isKeyWindow == true else { return false }
    let flags = event.modifierFlags.intersection([.command, .option, .shift, .control])
    guard (window?.firstResponder as? NSTextInputClient)?.hasMarkedText() != true else { return false }
    if flags == .command, event.charactersIgnoringModifiers?.lowercased() == "f" {
      searchFocused = true
      (window?.firstResponder as? NSTextView)?.selectAll(nil)
      return true
    }
    if event.keyCode == kVK_Escape, !practice.query.isEmpty {
      practice.query = ""
      return true
    }
    guard let index = KeyShortcut.numberIndex(for: event) else { return false }
    return practice.choose(index)
  }

  private var practicePage: some View {
    @Bindable var practice = practice
    return VStack(alignment: .leading, spacing: 12) {
      HStack {
        Text("guide_shortcut")
        Text(verbatim: KeyboardShortcuts.Name.popup.shortcut?.description ?? NSLocalizedString("guide_menu", comment: ""))
          .font(.headline).padding(.horizontal, 9).padding(.vertical, 4)
          .background(.quaternary, in: RoundedRectangle(cornerRadius: 6))
      }
      HStack {
        TextField("guide_try", text: $practice.query)
          .textFieldStyle(.roundedBorder).controlSize(.large)
          .focused($searchFocused)
          .onSubmit { _ = practice.choose(0) }
        Button("⌘F") { searchFocused = true }
          .accessibilityLabel(Text("search_placeholder"))
      }
      HStack(spacing: 10) {
        ForEach(Array(practice.results.enumerated()), id: \.element) { index, value in
          sampleCard(value, index: index)
        }
        if practice.results.isEmpty { Text("guide_empty") }
      }.frame(height: 66)
      HStack(spacing: 8) {
        Text(verbatim: "⌘ 1–9").fontWeight(.medium)
          .padding(.horizontal, 7).padding(.vertical, 3)
          .background(.quaternary, in: RoundedRectangle(cornerRadius: 5))
        Text("guide_paste")
      }.font(.callout)
      if let picked = practice.picked {
        HStack(spacing: 6) {
          Image(systemName: "checkmark.circle.fill").foregroundStyle(.blue)
          Text("guide_selected")
          Text(verbatim: picked).fontWeight(.medium)
          Text(practice.query.isEmpty ? LocalizedStringKey("guide_then_search") : "guide_clear").foregroundStyle(.secondary)
        }.font(.callout)
      } else {
        Text(practice.query.isEmpty ? LocalizedStringKey("guide_tip") : "guide_filtered").font(.callout).fixedSize(horizontal: false, vertical: true)
      }
    }
  }

  private func sampleCard(_ value: String, index: Int) -> some View {
    return Button { _ = practice.choose(index) } label: {
      VStack(alignment: .leading, spacing: 9) {
        HStack {
          Image(systemName: value == "Filo" ? "text.alignleft" : value.hasPrefix("#") ? "paintpalette" : "link")
            .foregroundStyle(.blue)
          Spacer()
          Text(verbatim: "⌘" + String(index + 1)).monospacedDigit().foregroundStyle(.secondary)
        }
        Text(verbatim: value).font(.callout.weight(.medium)).lineLimit(1).minimumScaleFactor(0.85)
      }
      .frame(width: 132, height: 64, alignment: .leading).padding(.horizontal, 10)
      .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
      .overlay(RoundedRectangle(cornerRadius: 10).stroke(practice.picked == value ? Color.blue : .clear))
    }.buttonStyle(.plain)
  }

  private var permissionPage: some View {
    VStack(alignment: .leading, spacing: 14) {
      if trusted {
        Label("guide_granted", systemImage: "checkmark.circle.fill").font(.headline)
      } else {
        Text("guide_drag").fixedSize(horizontal: false, vertical: true)
        HStack(spacing: 12) {
          HStack {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 42, height: 42)
            Text(verbatim: "Filo.app").font(.headline)
            Image(systemName: "hand.draw").foregroundStyle(.blue)
          }
          .padding(9).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
          .contentShape(Rectangle()).onDrag { Accessibility.dragItem() }
          .accessibilityElement(children: .combine).accessibilityHint(Text("guide_drag"))
          Spacer()
          Button("guide_settings") { failed = !Accessibility.openSettings() }.controlSize(.large)
        }
        if failed { Text("guide_failed").foregroundStyle(.red) }
        Button("guide_finder") {
          NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
        }.buttonStyle(.link)
      }
      Text(trusted ? LocalizedStringKey("guide_ready") : LocalizedStringKey("guide_manual")).font(.callout).fixedSize(horizontal: false, vertical: true)
    }
  }
}
