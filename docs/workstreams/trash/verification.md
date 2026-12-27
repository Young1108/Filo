# 回收站与设置验收

2026-12-27 17:47（中国标准时间） · Codex · 依据 Xcode 测试、本机窗口截图、辅助功能树与 SQLite 只读检查。

```mermaid
flowchart TD
  A["A 右键菜单、卡片菜单、列表或快捷键"] --> B{"B 操作目标"}
  B -->|文字输入中的退格| C["C 编辑文字"]
  B -->|当前项| D["D 保存删除时间"]
  B -->|全部清除| E["E 按既有偏好确认"] --> D
  D -->|保存失败| F["F 保持历史可见"]
  D -->|成功| G["G 从历史和搜索移除，进入回收站"]
  G -->|未满一小时| H["H 恢复并检查容量与置顶键"]
  G -->|到期或启动时已过期| I["I 清理记录和内容"]
```

- A–B 由 AppDelegate、Footer 和 StackStripView 共享操作定义。状态栏右键菜单由 `Footer.makeStatusMenu()` 单独构建，顺序固定为回收站、偏好设置、关于、退出。SharedStateTests 验证四项数量、顺序和无自动启用。面板三点菜单仍复用底部操作。
- D–I 由 History 和 TrashWindow 管理。SharedStateTests 验证重复移除、重新加载、3599 秒恢复、3600 秒拒绝恢复并删除、满容量时保留被替换项及其内容。时间边界使用注入时间，未实际等待一小时。未注入磁盘写入失败。
- AppearanceSettingsPane 的两种布局实测均为 542 × 562 点。对照深色模式原生截图检查首列对齐、置顶方向、搜索与底部菜单的禁用状态。GeneralSettingsPane 检查快捷键录制框、开关与底部入口。未覆盖所有本地化语言或 VoiceOver 朗读。
