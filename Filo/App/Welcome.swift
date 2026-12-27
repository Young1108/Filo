import SwiftUI
import KeyboardShortcuts

@MainActor
final class WelcomeWindow: NSObject, NSWindowDelegate {
  static let shared = WelcomeWindow()
  static var completed: Bool { UserDefaults.standard.bool(forKey: "welcomeCompleted") }
  private var window: NSWindow?

  func show(permissions: Bool = false) {
    let panel = window ?? NSWindow(contentRect: .zero, styleMask: [.titled, .closable, .miniaturizable],
                                   backing: .buffered, defer: false)
    panel.title = "Filo"
    panel.titlebarAppearsTransparent = true
    panel.isReleasedWhenClosed = false
    panel.delegate = self
    panel.isMovableByWindowBackground = false
    panel.level = permissions ? .floating : .normal
    panel.contentView = NSHostingView(rootView: WelcomeView(permissions: permissions, window: panel))
    panel.setContentSize(NSSize(width: 540, height: 380))
    if window == nil { panel.center() }
    window = panel
    NSApp.activate(ignoringOtherApps: true)
    panel.makeKeyAndOrderFront(nil)
  }

  func windowWillClose(_ notification: Notification) {
    UserDefaults.standard.set(true, forKey: "welcomeCompleted")
    window?.contentView = nil
    window = nil
  }
}

struct GuidePractice {
  var query = ""
  var picked: String?
  let examples = ["Filo", "developer.apple.com", "#2563EB"]
  var results: [String] {
    examples.filter { query.isEmpty || $0.localizedCaseInsensitiveContains(query) }
  }
}

struct WelcomeView: View {
  @State var permissions: Bool
  weak var window: NSWindow?
  @State private var practice = GuidePractice()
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
    .frame(width: 540, height: 380)
    .background(Color(nsColor: .windowBackgroundColor))
    .tint(.blue)
    .task(id: permissions) {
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

  private var practicePage: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Text("guide_shortcut")
        Text(verbatim: KeyboardShortcuts.Name.popup.shortcut?.description ?? NSLocalizedString("guide_menu", comment: ""))
          .font(.headline).padding(.horizontal, 9).padding(.vertical, 4)
          .background(.quaternary, in: RoundedRectangle(cornerRadius: 6))
      }
      TextField("guide_try", text: $practice.query)
        .textFieldStyle(.roundedBorder).controlSize(.large)
        .onChange(of: practice.query) { practice.picked = nil }
        .onSubmit { practice.picked = practice.results.first }
      HStack(spacing: 10) {
        ForEach(practice.results, id: \.self) { value in
          Button { practice.picked = value } label: {
            VStack(alignment: .leading, spacing: 9) {
              Image(systemName: value == "Filo" ? "text.alignleft" : value.hasPrefix("#") ? "paintpalette" : "link")
                .foregroundStyle(.blue)
              Text(verbatim: value).font(.callout.weight(.medium)).lineLimit(1).minimumScaleFactor(0.85)
            }
            .frame(width: 132, height: 64, alignment: .leading).padding(.horizontal, 10)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(practice.picked == value ? Color.blue : .clear))
          }.buttonStyle(.plain)
        }
        if practice.results.isEmpty { Text("guide_empty") }
      }.frame(height: 66)
      Text(LocalizedStringKey(practice.picked == nil ? "guide_tip" : "guide_success"))
        .font(.callout).fixedSize(horizontal: false, vertical: true)
    }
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
