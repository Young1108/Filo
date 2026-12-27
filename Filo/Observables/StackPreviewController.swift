import Defaults
import Observation

/// Controls the preview bubble shown above the selected card in stack layout.
/// Unlike `SlideoutController` it never resizes the window.
@Observable
class StackPreviewController {
  enum State {
    case closed
    case open

    var isOpen: Bool { self == .open }
  }

  var state: State = .closed

  private var autoOpenTask: Task<Void, Never>?
  private var autoOpenSuppressed = false
  private var autoOpenEnabled = true

  func startAutoOpen() {
    // The bubble never opens automatically in the stack layout: it is toggled
    // explicitly with the space bar.
    cancelAutoOpen()
  }

  func cancelAutoOpen() {
    autoOpenTask?.cancel()
    autoOpenTask = nil
  }

  func enableAutoOpen() {
    autoOpenEnabled = true
  }

  func disableAutoOpen() {
    autoOpenEnabled = false
    cancelAutoOpen()
  }

  func resetAutoOpenSuppression() {
    autoOpenSuppressed = false
  }

  func togglePreview() {
    cancelAutoOpen()

    if state.isOpen {
      autoOpenSuppressed = true
      state = .closed
    } else {
      autoOpenSuppressed = false
      guard AppState.shared.navigator.leadHistoryItem != nil else { return }
      state = .open
    }
  }

  func close() {
    cancelAutoOpen()
    state = .closed
  }
}
