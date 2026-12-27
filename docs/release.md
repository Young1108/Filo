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
