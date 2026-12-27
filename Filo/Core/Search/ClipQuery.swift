import Foundation

/// 仅解析已知前缀，普通查询中的邮箱、代码和正则仍按原样匹配。
struct ClipQuery {
  enum Kind { case image, text, file }
  var kind: Kind?
  var pinnedOnly = false
  var day: DateInterval?
  var source: String?
  let text: String

  init(_ input: String, now: Date = .now, calendar: Calendar = .current) {
    var rest = input[...]
    while rest.first == "@" {
      let token = rest.prefix { !$0.isWhitespace }
      switch token.lowercased() {
      case "@图片", "@image": kind = .image
      case "@文本", "@text": kind = .text
      case "@文件", "@file": kind = .file
      case "@置顶", "@pin": pinnedOnly = true
      case "@今天", "@today": day = calendar.dateInterval(of: .day, for: now)
      case "@昨天", "@yesterday":
        day = calendar.date(byAdding: .day, value: -1, to: now)
          .flatMap { calendar.dateInterval(of: .day, for: $0) }
      default:
        guard token.lowercased().hasPrefix("@app:"), token.count > 5 else {
          text = String(rest)
          return
        }
        source = String(token.dropFirst(5))
      }
      rest = rest.dropFirst(token.count).drop(while: { $0.isWhitespace })
    }
    text = String(rest)
  }

  func matches(_ entry: HistoryItemDecorator) -> Bool {
    if let day, !(day.start..<day.end).contains(entry.item.lastCopiedAt) { return false }
    if pinnedOnly && !entry.isPinned { return false }
    switch kind {
    case .image where !entry.hasImage: return false
    case .text where entry.hasImage || entry.hasFileURLs: return false
    case .file where !entry.hasFileURLs: return false
    default: break
    }
    if let source {
      return entry.item.application?.localizedCaseInsensitiveContains(source) == true ||
        entry.application?.localizedCaseInsensitiveContains(source) == true
    }
    return true
  }
}
