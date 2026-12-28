Filo 1.3.1 修复从访达复制 Excel（`.xlsx`）等文件后，经 Filo 粘贴时变成文件图标图片的问题。

### [下载 Filo 1.3.1 安装包](https://github.com/Young1108/Filo/releases/download/v1.3.1/Filo-1.3.1-arm64.dmg)

适用于 Apple 芯片 Mac，需 macOS 26 或更高版本。打开 DMG，将 Filo 拖入“应用程序”后再启动。安装包采用临时签名，未经 Apple 公证，macOS 可能阻止首次打开。也可[从源码构建](https://github.com/Young1108/Filo/blob/v1.3.1/docs/build-and-deploy.md)。

### 修复

- 不再将访达附带的文件图标数据（`com.apple.icns` / `CorePasteboardFlavorType 0x69636E73`）保存到历史库或写回剪贴板，避免 macOS 将其合成为 `public.tiff` 图标图片。
- 写回剪贴板时先通过 `writeObjects` 写入文件项，再附加辅助文本，避免为文件记录创建前置非文件剪贴板项；多文件复制同样保持与文件数量一致的剪贴板项。
- 采集与写回时将 `file:///.file/id=...` 文件引用 URL 解析为标准文件路径 URL，提升跨应用粘贴兼容性。
- 启动时自动清理历史库中已保存的文件图标数据，并规范化已有文件引用 URL，旧记录无需重新复制即可恢复正常粘贴。

### 升级

从 Filo 1.3.0 升级前请先退出旧版本，再替换应用。历史、回收站和偏好设置保存在本机数据目录，升级不会清除。

[下载 SHA-256 校验文件](https://github.com/Young1108/Filo/releases/download/v1.3.1/Filo-1.3.1-arm64.dmg.sha256)
