Filo 1.2.0 加入回收站，并改进设置页和菜单入口。

### [下载 Filo 1.2.0 安装包](https://github.com/Young1108/Filo/releases/download/v1.2.0/Filo-1.2.0-arm64.dmg)

适用于 Apple 芯片 Mac，需 macOS 26 或更高版本。打开 DMG，将 Filo 拖入“应用程序”后再启动。安装包采用临时签名，未经 Apple 公证，macOS 可能阻止首次打开。也可[从源码构建](https://github.com/Young1108/Filo/blob/v1.2.0/docs/build-and-deploy.md)。

### 新功能

- 清除单项或全部清除会先移入回收站，60 分钟内可恢复。退出 Filo 不会重置保留期限。
- 回收站提供原生窗口，显示自动删除时间和可恢复内容。
- 右键点击菜单栏图标时，只保留回收站、偏好设置、关于和退出，并按该顺序显示。
- 历史已满时恢复回收站记录，会把末尾的未置顶记录移入回收站。
- 设置页固定布局控件位置，卡片模式的置顶方向改为左侧和右侧，减少切换时的界面跳动。
- 构建目录、安装备份和 DMG 不再进入 Spotlight 索引，避免 Alfred 或聚焦显示重复的 Filo 应用。

### 升级

从 Filo 1.1.0 升级时请先退出旧版本，再替换应用。回收站记录保存在本机数据库中，升级后仍按删除时间清理。若需从其他兼容数据库迁入记录，请在首次启动前阅读[历史迁移说明](https://github.com/Young1108/Filo/blob/v1.2.0/docs/build-and-deploy.md#迁移历史)。

[下载 SHA-256 校验文件](https://github.com/Young1108/Filo/releases/download/v1.2.0/Filo-1.2.0-arm64.dmg.sha256)
