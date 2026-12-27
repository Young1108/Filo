# Filo 架构与测试

## 关键路径

```mermaid
flowchart TD
  A["A 读取剪贴板"] --> B{"B 类型及来源允许？"}
  B -->|否| X["X 忽略，不写入"]
  B -->|是| C["C 保存历史和生成标题"]
  C --> D["D 横向卡片"]
  C -->|图片| E["E 本机 Vision 识字"]
  E -->|成功| F["F 解析筛选条件和匹配标题"]
  E -->|无文字或失败| D
  D -->|输入| F
  F -->|有结果| G["G 选中首项"]
  F -->|空结果| H["H 修改或清空查询"]
  H --> D
  G --> I["I 预览或编辑"]
  I -->|保存| F
  G --> J["J 复制或粘贴"]
```

| 检查点 | 实现位置 | 验证范围 |
| --- | --- | --- |
| A、B、X | `Filo/Core/Clipboard/Clipboard.swift` | 单元测试使用独立剪贴板，覆盖文本、图像、文件和忽略条件 |
| C、E | `Filo/Core/Storage/Storage.swift`、`Filo/Models/HistoryItem.swift` | 内存历史与系统 Vision 识字测试通过。识字失败仍可按类型找图 |
| D | `Filo/Core/Imaging/CardThumbnail.swift`、`Filo/Views/Stack/` | 缩略图限长边 440 像素，验证取消与重试。检查 1,214 点宽的原生窗口、浅色和深色卡片、选中边界、图片和时间位置 |
| F、G、H | `Filo/Core/Search/`、`Filo/Observables/History.swift` | 验证日期零点、置顶与类型的前后顺序、应用名、未知前缀和搜索清空 |
| I | `Filo/Presentation/StackSearchState.swift`、`Filo/Observables/Popup.swift` | 面板定向测试覆盖右移、首次输入、多词空格、Esc 分层退出、空格预览和关闭后重开 |
| J | `Filo/Core/Clipboard/HistoryItemAction.swift` | 仅在隔离环境验证。未跑控制其他应用的 UI 测试，未验证真实辅助功能授权后的跨应用粘贴 |

[构建与测试](build-and-deploy.md#验证构建)介绍了隔离测试环境和面板测试的启动方式。面板测试会短暂取得焦点，请在桌面空闲时运行。

## 搜索延迟

将常规测试命令中的测试目标替换为 `'-only-testing:FiloTests/SharedStateTests/searchLatency()'`，查看 `QUERY_MS` 和 `QUERY_HOST`。

测试向内存库写入 200 条短标题，依次查询 20 个不同的唯一关键词，记录从设置 `searchQuery` 到第一条匹配记录和选中项更新的耗时。P95 达到 100 毫秒会触发回归检查。测试不含键盘事件派发、屏幕绘制、图片识字和应用启动。

## 检索范围和 Agent 取舍

当前查询只处理本地标题、OCR 文本和结构化条件。导入新图片会调用本机 Vision，输入查询时不重复识字。没有新增常驻推理服务、向量数据库或模型下载。

如后续确实需要“上周那张带柱状图的截图”这类查询，适合在用户主动调用时先把日期和类型转换为已有筛选条件，再对候选图片做语义判断。需要独立评估延迟、内存、敏感内容授权和离线降级。当前版本未实现这一步。

## 数据迁移

`python3 scripts/test-import.py` 的两项测试通过。覆盖模拟 WAL、二进制内容、偏好白名单、条数保护、已有目标和无效库拒绝。未读取个人历史库，也未验证所有旧版本的 SwiftData 模型兼容性。详见[迁移说明](build-and-deploy.md#迁移历史)。
