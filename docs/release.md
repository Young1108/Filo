# Filo 安装包

## 本地打包

按[构建步骤](build-and-deploy.md)生成安装包。文件名包含应用版本与架构。打包脚本在临时目录处理应用副本，默认带背景和“应用程序”链接。背景生成失败时会回退到基础镜像。临时签名保留沙盒权限。

```sh
cd dist
shasum -a 256 -c Filo-1.0.0-arm64.dmg.sha256
hdiutil verify Filo-1.0.0-arm64.dmg
```

分发前挂载镜像，检查应用名、图标、版本、签名、沙盒权限和目标路径。校验和用于确认文件与构建产物一致。面向公网分发还需要 Developer ID 签名和公证。对已签名的应用打包时传入 `FILO_APP`，并设 `FILO_ADHOC_SIGN=0` 保留签名。

## 仓库发布

普通分支推送不创建安装包或 Release。需要发布时先确认版本、构建号、提交与标签唯一性。以下途径选其一。

- **Actions 手工构建**　在 Release DMG 工作流中输入版本号，从普通分支运行即可下载工作流产物。推送 `v*` 标签会另外创建草稿 Release。
- **本地创建草稿**　确认 `gh` 已登录且具有发布权限，`origin` 指向 `Young1108/Filo`，工作树干净且 HEAD 与远端 main 一致。例如执行 `./scripts/release-github.sh v1.0.0`，使用与应用版本一致的新标签。脚本会构建、打包并将 DMG 和校验文件上传至草稿。

草稿需人工核对后发布。保留上一版安装包和独立的数据备份，方便回退。

## 更新品牌素材

在仓库根目录用 `xcrun swift scripts/render-icon.swift` 生成应用图标、菜单栏模板图和文档图标。用 `xcrun swift scripts/generate-dmg-background.swift` 生成安装背景。提交前查看小尺寸图标和实际挂载窗口。

## 面向用户的 Developer ID 公证包

从 GitHub 分发前，在维护者的 Mac 上配置 [Developer ID Application 证书](https://developer.apple.com/developer-id/)及配对私钥，并使用所属团队的公证凭据。请勿将私钥、专用密码或凭据文件提交到仓库。以下命令会将应用及安装镜像提交给 Apple，成功后仅输出本地文件。

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
security find-identity -v -p codesigning
# 首次使用时按交互提示将公证凭据存入钥匙串
xcrun notarytool store-credentials Filo-notary
export FILO_DEVELOPER_ID="Developer ID Application: 证书中的名称 (团队ID)"
./scripts/notarize-release.sh
```

使用其他钥匙串配置名称时设置 FILO_NOTARY_PROFILE。脚本校验证书和公证凭据，启用强化运行时与安全时间戳，先公证应用并附加票据，再签名、公证并验证 DMG。校验文件在最终附加票据后生成。只有本次脚本成功退出后才可使用 `dist/notarized/` 下对应版本的 DMG 和 SHA-256 文件。

发布时从该目录选择这两个文件。不要用默认打包脚本、现有草稿脚本或标签工作流生成的临时签名产物替换它们。现有 v1.0.0 无法通过修改 README 取得公证。发布新版本前更新版本与构建号，在另一台 Mac 上通过浏览器下载，拖入“应用程序”，断网后验证首次打开、正常来源确认、入门练习和可选辅助功能授权。

应用公证与系统辅助功能授权相互独立。首次使用时，用户仍需自行决定是否允许模拟粘贴。参考 [Apple 公证说明](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution) 和 [辅助功能授权说明](https://support.apple.com/guide/mac-help/allow-accessibility-apps-to-access-your-mac-mh43185/mac)。
