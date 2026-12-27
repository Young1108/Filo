# 菜单栏与布局验证

2026-12-27 17:28（中国标准时间） · Codex · 依据本机 macOS 菜单栏、窗口坐标、SwiftUI 渲染和 Xcode 测试。

```mermaid
flowchart TD
  A["A 通用或外观设置"] --> B["B 菜单栏显示偏好"]
  B --> C["C FiloMenu 状态项"]
  C -->|空间受限| D["D 检查系统菜单栏允许项和排列位置"]
  A --> E{"E 选择布局"}
  E -->|卡片| F["F 屏幕底部"]
  E -->|列表| G["G 默认光标，可手动改位置"]
  G --> H["H 根据鼠标所在屏幕和剩余高度定位"]
  H --> I["I 限制搜索与预览后的窗口范围"]
```

- A–D 对应 AppDelegate、MenuIcon 和通用设置。系统允许项已打开，应用内开关已打开。模板图包含有效图形。为状态项设置固定名称，并在本机单独调整该项的排列位置后，在未展开折叠区时看到了 F 图标。未在应用中强制其他用户使用相同的排列位置。
- E–G 对应 AppearanceSettingsPane 和 Defaults.Keys。通过原生设置窗口切换为垂直列表，检查位置为光标。手动选择其他位置仍可用。横向卡片继续独立停靠。
- H–I 对应 PopupPosition、FloatingPanel 和 SlideoutController。检查实际窗口与指针的相对位置。cursorPlacement 验证负坐标屏幕、边角翻转和高度上限。多显示器以模拟坐标测试，未接入第二台实体显示器。
- StackCardView 使用固定页脚。用合成记录按住 Command 的渲染夹具验证快捷键与正文分离。通用设置检查了登录启动、菜单栏开关、录制快捷键和搜索模式。
