import Foundation

/// 查询与输入法组字分开。空查询时文本框仍保持第一响应者，不能靠转发第一个按键启动搜索。
struct StackSearchState {
  var composing = false

  func isVisible(query: String) -> Bool { composing || !query.isEmpty }
}
