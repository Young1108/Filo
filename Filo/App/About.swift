import AppKit

final class About {
  @objc func openAbout(_ sender: NSMenuItem?) {
    NSApp.activate()
    let license = Bundle.main.url(forResource: "LICENSE", withExtension: nil)
    let credit = NSMutableAttributedString(string: "Filo · MIT License")
    if let license {
      credit.addAttribute(.link, value: license, range: NSRange(location: 7, length: 11))
    }
    NSApp.orderFrontStandardAboutPanel(options: [.credits: credit])
  }
}
