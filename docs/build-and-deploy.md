# 构建和安装 Filo

本地脚本构建 Apple 芯片版本，最低系统为 macOS 26。安装完整 Xcode 并完成首次启动，在项目根目录执行以下命令。首次解析 Swift Package 需要联网，依赖版本由工程内的 `Package.resolved` 固定。

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
./scripts/build-release.command
./scripts/package-dmg.sh
```

构建日志在 `.build/filo-release.log`。可直接打开 `.build/Build/Products/Release/Filo.app`，或从 `dist/` 的 DMG 拖入“应用程序”。本机临时签名没有 Developer ID 和公证。若从外部下载的副本受系统限制，可审阅代码后在本机重新构建。

## 迁移历史

Filo 的应用标识符为 `com.young1108.Filo`。全新安装使用独立的历史和偏好。无需保留旧数据时可以跳过本节。

1. 退出两个版本。备份旧版完整数据目录，包括同目录中的 WAL 文件及偏好 plist。不要将剪贴板数据库提交或上传。
2. **首次启动 Filo 前**，找到旧版应用支持目录里的 `Storage.sqlite`。在终端中把示例路径换成实际路径。仅导入历史时去掉第二行和第一行的反斜杠。
3. 导入后启动 Filo，检查置顶、记录条数、图片预览和忽略规则。确认无误前保留备份。系统权限、登录项和默认布局需重新检查。

```sh
python3 scripts/import-history.py "/旧版应用支持目录/Storage.sqlite" \
  --preferences "/旧版偏好目录/旧版标识符.plist"
```

工具以只读方式打开源库，用 SQLite 备份接口生成快照，检查完整性和必要数据表。目标为 `~/Library/Containers/com.young1108.Filo/Data/Library/Application Support/Filo/Storage.sqlite`。只导入脚本白名单内的偏好和快捷键。记录数超过上限时会提高新库的历史上限，避免首次加载截断。

已有目标库时工具拒绝覆盖或合并。导入偏好时也不会替换已有文件。工具面向相同结构的数据库，表检查无法证明所有旧版本都兼容。遇到报错，保留两个目录并回到旧版核对。不要删除新库后强行重试。

## 验证构建

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
xcodebuild -project Filo.xcodeproj -scheme Filo -derivedDataPath .build \
  -destination 'platform=macOS,arch=arm64' CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM="" \
  -disableAutomaticPackageResolution -skipPackageUpdates -enableCodeCoverage NO \
  -only-testing:FiloTests test
python3 scripts/test-import.py
```

常规单元测试使用内存数据库和独立剪贴板。单独测试面板时，请在空闲的桌面运行以下命令。面板会短暂取得键盘焦点，运行时避免键入其他文字。完整的 `FiloUITests` 会操作外部应用和系统剪贴板，建议使用独立测试账户。

```sh
TEST_RUNNER_FILO_PANEL_TEST=1 xcodebuild -project Filo.xcodeproj -scheme Filo -derivedDataPath .build \
  -destination 'platform=macOS,arch=arm64' CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM="" \
  -disableAutomaticPackageResolution -skipPackageUpdates -enableCodeCoverage NO \
  '-only-testing:FiloTests/SharedStateTests/stackInteraction()' \
  '-only-testing:FiloTests/SharedStateTests/panelBackspace()' test
```

## 本机替换与回退

如需直接替换本机安装，先退出 Filo，再执行 `./scripts/deploy-local.sh`。脚本校验签名后将现有应用备份到 `.build/Filo-backups/`，再放入新应用。恢复时退出 Filo，把备份移到别处并将它改回 `Filo.app`。应用备份不含历史库，数据备份须单独保留。构建脚本在 `.build` 写入 `.metadata_never_index`，备份也会保留在该目录内，避免副本进入 Spotlight。
