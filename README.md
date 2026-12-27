<div align="center">

<img src="https://raw.githubusercontent.com/Young1108/Filo/v1.2.0/docs/assets/filo.png" width="84" height="84" alt="">

# Filo

**一款轻量、原生、支持智能检索的 macOS 剪贴板工具**

按 <kbd>⇧</kbd> <kbd>⌘</kbd> <kbd>C</kbd> 呼出历史，直接打字就能搜索文本和截图里的文字。

**[下载 Filo 1.2.0](https://github.com/Young1108/Filo/releases/download/v1.2.0/Filo-1.2.0-arm64.dmg)** · [Agent 安装](#让-agent-帮我安装) · [快捷演示](#搜索和快速粘贴) · [所有版本](https://github.com/Young1108/Filo/releases) · [English](README.en.md)

Apple 芯片 · macOS 26+ · MIT

</div>

[![Filo 剪贴板卡片](https://raw.githubusercontent.com/Young1108/Filo/v1.2.0/docs/assets/overview.png)](docs/assets/overview.png)

<p align="center">
  <a href="docs/assets/overview.png">卡片原图</a> ·
  <a href="docs/assets/preview.png">长文本预览</a> ·
  <a href="docs/assets/search.png">搜索界面</a>
</p>

## 安装

打开 DMG，将 Filo 拖入「应用程序」。安装包采用临时签名，尚未经过 Apple 公证，macOS 可能阻止首次启动。 [SHA-256](https://github.com/Young1108/Filo/releases/download/v1.2.0/Filo-1.2.0-arm64.dmg.sha256)

## 让 Agent 帮我安装

<details>
<summary>展开并复制安装提示词</summary>

把下面的提示词复制给能操作这台 Mac 的 Agent。

```text
请帮我在这台 Mac 上安装 Filo，并验证能否正常启动。

1. 检查芯片、macOS 版本和已安装的 Filo 版本。若已是最新版，直接验证启动。
2. 从 https://github.com/Young1108/Filo/releases/latest 查看最新正式版。
   确认系统兼容后，下载对应的 DMG 和同版本的 .sha256 文件。
3. 核对 DMG 的 SHA-256。若不兼容、缺少校验文件或校验失败，请停止并说明原因。
4. 将 Filo.app 安装到「应用程序」，完成后推出安装镜像。
   如需替换旧版，请先征得我同意。保留现有设置和历史，不读取剪贴板内容。
5. 启动 Filo，告诉我安装版本、路径和启动结果，并指导我呼出面板。
   若系统拦截启动或需要授权，请告诉我如何手动处理，不要绕过系统安全检查。
```

</details>

## 第一次使用

1. 升级前先退出旧版本。需要导入旧记录时，请在首次启动前阅读[迁移说明](docs/build-and-deploy.md#迁移历史)。
2. 从「应用程序」打开 Filo。用入门页的三张示例卡片练习搜索和选择，练习不会改写剪贴板。
3. 复制两段文字，按 **⇧⌘C** 呼出卡片，用方向键选中较早的那段。按 **Return** 复制，再回到目标应用按 **⌘V** 粘贴。

想一步粘贴？在「通用 → 入门与权限」打开辅助功能设置，把引导页里的 Filo.app 拖到系统列表中，再手动打开开关。之后选中记录，按 **⌥ Return** 即可直接粘贴。仅复制、搜索和预览可跳过授权。

## 搜索和快速粘贴

在目标应用里把光标放到要粘贴的位置。按 <kbd>⇧</kbd> <kbd>⌘</kbd> <kbd>C</kbd> 呼出历史，松开这三个键。

| 想做什么 | 试一试 |
| --- | --- |
| 直接粘贴第 2 项 | 按住 <kbd>⌘</kbd> 查看编号，再按 <kbd>2</kbd>。面板关闭，内容粘贴到光标处。 |
| 先搜索再粘贴 | 直接输入关键词，或按 <kbd>⌘</kbd> <kbd>F</kbd> 展开搜索框。结果会重新编号，按 <kbd>⌘</kbd> <kbd>1</kbd> 粘贴第一个带编号的结果。 |
| 修改搜索词 | 按退格键逐字删除。用 ⌘F 打开的搜索框可按 Esc 收起。 |

卡片和垂直列表都支持 **⌘ + 1–9**，对应当前结果中前九条未置顶记录。置顶项保留自己的快捷键。数字快捷键始终直接粘贴，需要辅助功能权限。普通数字可直接输入，⇧2 仍可在美式键盘上输入 `@`。

**先用示例练习**　打开「通用 → 入门与权限」，按 ⌘2 模拟粘贴第二张卡片。输入 `apple` 后，`developer.apple.com` 会从第 2 项变为第 1 项。按 ⌘1 再试一次，系统剪贴板和当前文档都不会改变。

底部卡片排列支持用鼠标滚轮横向浏览。卡片溢出时，底部留白处会显示一条细窄的位置条，可拖动快速定位；卡片不足一屏时自动隐藏，不额外占用高度。触控板的横向手势保持原生惯性滚动。

## 找回一张截图

假设你记得昨天截过一张报价单，却忘了文件名。呼出 Filo，直接输入 `@昨天 @图片 报价`。前两个条件限定日期和类型，最后一个词匹配截图里识别出的文字。

| 想找什么 | 在面板中输入 |
| --- | --- |
| 昨天截图中的报价 | `@昨天 @图片 报价` |
| 今天从 Safari 复制的网址 | `@今天 @app:safari https` |
| 置顶的会议记录 | `@置顶 @文本 会议` |
| 从备忘录复制的地址 | `@app:notes 地址` |
| 最近复制的文件 | `@文件` |

![搜索结果](https://raw.githubusercontent.com/Young1108/Filo/v1.2.0/docs/assets/search.png)

**搜不到时**，先去掉关键词，保留 `@图片` 或来源应用。Filo 使用 Apple Vision 在本机识别图片文字，识别完成后会更新结果。没有可读文字的图片可按日期、来源或类型查找，目前不支持按画面描述搜索。

- 筛选条件放在关键词前，用空格隔开。也支持 `@image`、`@text`、`@file`、`@pin`、`@today` 和 `@yesterday`。
- 日期按本机时区和最后复制时间计算。同一类条件出现多次时，采用最后一个。应用名和应用标识符都支持部分匹配。
- 默认搜索标题，忽略大小写。普通文本的自动标题最多取前 1,000 个字符。可在「通用」切换模糊、正则或混合匹配。

## 常用快捷键

以下为默认设置。若开启了自动粘贴，复制与粘贴的组合键会相应变化。

| 操作 | 默认按键 |
| --- | --- |
| 呼出历史 | Shift + Command + C |
| 展开搜索框 | Command + F |
| 直接粘贴带编号的记录 | Command + 1–9 |
| 选择上一张或下一张卡片 | ← 或 → |
| 复制 | Return |
| 直接粘贴 | Option + Return |
| 粘贴为纯文本 | Option + Shift + Return |
| 展开或收起预览 | 搜索框为空时按空格，或按 Control + 空格 |
| 编辑文本并保存 | Command + E，修改后按 Command + Return |
| 置顶或取消置顶 | Option + P |
| 删除所选记录 | Option + Delete |
| 依次收起预览、清空搜索、关闭面板 | Esc |

搜索时空格可正常输入。若 Control + 空格与输入法切换冲突，可在「通用」更改预览快捷键。[排查快捷键失效](docs/keyboard-shortcut-password-fields.md)

## 隐私与历史记录

历史保存在本机沙盒中，默认保留 200 条未置顶记录。搜索和图片文字识别均在本机完成，无需账号或 API 密钥。建议在「忽略」中排除密码管理器，也可以按数据类型或正则表达式过滤敏感内容。

**回收站**

选中记录后，在未展开搜索且没有输入时，按 Backspace 清除当前项，无需确认。右键菜单栏图标或打开卡片右侧的「…」，选择「回收站」即可在 **60 分钟内** 恢复单项或批量清除的记录。退出期间到期的记录会在下次启动时清理。[查看回收站界面](docs/assets/trash.png)

## 从源码构建

安装完整的 Xcode 和 macOS 26 或更新的 SDK。在仓库根目录执行以下命令，首次构建需要联网下载 Swift Package 依赖。

```sh
./scripts/build-release.command
./scripts/package-dmg.sh
```

构建产物位于 `.build/Build/Products/Release/Filo.app`，安装包与校验文件位于 `dist/`。

[构建与迁移](docs/build-and-deploy.md) · [架构与测试](docs/architecture.md) · [打包与发布](docs/release.md) · [MIT 许可证](LICENSE)
