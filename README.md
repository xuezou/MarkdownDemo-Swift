# Mano

面向程序员的开源原生 Markdown 工具：macOS 双栏编辑与阅读，iPhone 保留渲染 Demo 列表。

**macOS 下载：**[下载 Mano 0.0.4 DMG](https://github.com/xuezou/MarkdownDemo-Swift/releases/download/v0.0.4/Mano-V0.0.4-20261217.dmg) · [全部版本](https://github.com/xuezou/MarkdownDemo-Swift/releases)。适用于搭载 Apple 芯片的 Mac，需 macOS 14 或更高版本。应用已签名，安装包已通过 Apple 公证；`Source code` 是源码压缩包。

## macOS 编辑器

- 支持打开和保存 Markdown 文件，以及源码、双栏、阅读三种模式。
- 提供原生查找替换、字数统计、预览明暗切换和代码块复制。
- 标题大纲支持层级展示、收起侧栏，以及跳转到对应源码和预览内容。
- 双栏模式可跟随编辑位置定位预览内容块，工具栏可关闭联动。
- 支持文内标题链接，例如 `[安装](#安装)`；重复标题依次使用 `-1`、`-2` 后缀。
- 表格、Mermaid 流程图和时序图采用原生组件展示。

大纲与定位通过 [MarkdownDocumentIndex](MarkdownDemo/MarkdownDemo/MarkdownDocumentIndex.swift) 复用 `swift-markdown` 的语法树与源码范围，编辑操作仍由原生 `NSTextView` 处理。当前联动以内容块为单位；段落、代码块和图表内部不做逐行同步。

### 本地图片

预览支持独立成段的本地 PNG、JPEG 图片，包括相对路径和引用式图片；带中文、空格或百分号的文件名可正常解析。

```markdown
![示例截图](assets/screenshot.png)
```

编辑或双栏模式下，可通过工具栏的插图按钮选择图片，也可将 PNG/JPEG 文件拖到源码中的目标位置。图片会复制到文档旁的 `assets/`，同名文件自动添加后缀，源码插入相对路径。未保存的文档会先打开系统保存对话框；取消保存不会插图。导入期间若正文发生变化，导入会停止，不覆盖新输入。

插入引用支持原生撤销、重做；撤销不删除图片文件。将文档与 `assets/` 一起移动可保留图片引用；另存为其他目录不会自动迁移图片，会提示复制资源。大图在后台缩略解码，缺失或损坏的图片显示说明和重试按钮。

当前不加载网络图片，不处理 SVG、动画或正文内的图片混排。

### 文件夹工作区

通过 **File > Open Folder...**（`⌘⇧O`）或工具栏文件夹按钮打开本地目录。侧栏的 **Files** 用于浏览目录并打开、切换 `.md` 和 `.markdown` 文件；**Outline** 显示当前文档的标题大纲。

同一次运行中的文档窗口共享一个工作区。目录按需读取，跳过隐藏项、符号链接和应用包。外部增删文件后，点击目录名旁的刷新按钮。切换或关闭文件夹不会关闭文档，保存和撤销仍由各文档独立处理。暂不在重启后恢复工作区。

### 工作区终端（0.0.5 开发中）

通过 **Terminal > Show Terminal**、左下角的终端按钮或 `Control` + 反引号打开底部面板。尚未打开工作区时，先选择文件夹。只打开 Markdown 文件或文件夹不会启动 shell。

- 每个工作区使用一个本地交互式登录 shell，从工作区根目录启动。可拖动分隔线调整高度，使用 `Ctrl+C` 中断前台命令。
- 隐藏面板或切换文档会保留进程和输出。切换、关闭工作区或结束运行中的会话前会要求确认。输入 `exit` 后保留输出，可点击重启按钮。
- 终端命令使用当前用户权限，工作区只是初始目录，不是文件访问边界。可手动运行已安装的 CLI；Mano 不会自动执行 Markdown 中的命令或接入特定 AI 服务。

从源码构建 macOS 版时，首次使用 [SwiftTerm 1.99.6](https://github.com/migueldeicaza/SwiftTerm/releases/tag/v1.99.6) 可能需要在 Xcode 中检查并启用 [SwiftTermBuildInfoPlugin](https://github.com/migueldeicaza/SwiftTerm/blob/v1.99.6/Plugins/SwiftTermBuildInfoPlugin/plugin.swift)。该插件生成版本信息和终端能力表。此功能尚未包含在 0.0.4 安装包中。

## iOS 自定义 Markdown 渲染实践：从成品库到可魔改 Demo

如果你的 Markdown 渲染需求比较常规，比如标题、列表、引用、代码块、图片、链接等基础能力，建议优先尝试更成熟的成品库，例如 `swift-markdown-ui`。这类库已经处理了大量边界情况，接入成本低，也更适合快速上线。

但如果你的需求比较“非标准”，例如：

- 自定义字体、颜色、间距
- 深度适配产品 UI 风格
- 对表格、引用、代码块做特殊样式
- 支持自定义语法
- 支持类 LaTeX 公式
- 需要控制每一种 Markdown block 的渲染方式

那就可以参考这个 demo 的思路，自己做一套可魔改的 Markdown 渲染器。

---

## 一、整体思路

这个 demo 的核心不是做一个完整 Markdown 标准实现，而是实现一个“够用且可控”的渲染管线。

整体流程大概是：

```swift
Markdown 文本
   ↓
预处理特殊语法，比如 LaTeX
   ↓
按 block 分割内容
   ↓
识别 block 类型
   ↓
分别渲染标题、段落、列表、代码块、表格、引用等
   ↓
输出 AttributedString
   ↓
SwiftUI Text 展示
```

核心入口类似：

```swift
static func render(markdown: String) -> AttributedString {
    let (processedMarkdown, formulas) = preprocessLaTeX(markdown)
    let blocks = splitIntoBlocks(processedMarkdown)

    var result = AttributedString()

    for block in blocks {
        let renderedBlock = renderBlock(block, formulas: formulas)
        result += renderedBlock
        result += AttributedString("\n\n")
    }

    return result
}
```

这种方式的优点是简单、直接、可控。

缺点也很明显：它不是完整 Markdown parser，复杂嵌套、HTML、图片、任务列表等能力需要逐步补。

---

## 二、为什么不用纯 `AttributedString(markdown:)`

iOS 原生的 `AttributedString(markdown:)` 很方便，但它更适合行内 Markdown，例如：

```markdown
这是 **加粗**，这是 *斜体*，这是 `code`
```

如果你想控制整块内容，比如：

- 标题字体大小
- 代码块背景
- 引用块样式
- 表格排版
- LaTeX 公式展示

仅靠系统 Markdown 解析就不够灵活了。

所以 demo 采用了一个折中方案：

- block 级别自己解析
- inline 级别交给 `AttributedString(markdown:)`
- 特殊语法自己预处理

这样既不用从零实现全部 Markdown，又能保留足够的自定义空间。

---

## 三、Block 级解析

demo 里先通过空行把 Markdown 分成多个 block：

```swift
private static func splitIntoBlocks(_ markdown: String) -> [String]
```

然后根据内容判断 block 类型：

```swift
if trimmed.hasPrefix("```") {
    return renderCodeBlock(trimmed)
}

if isOrderedList(trimmed) {
    return renderOrderedList(trimmed, formulas: formulas)
}

if isUnorderedList(trimmed) {
    return renderUnorderedList(trimmed, formulas: formulas)
}

if isTable(trimmed) {
    return renderTableBlock(trimmed, formulas: formulas)
}

if trimmed.hasPrefix(">") {
    return renderBlockQuote(trimmed, formulas: formulas)
}

if let headingLevel = detectHeadingLevel(trimmed) {
    return renderHeading(trimmed, level: headingLevel, formulas: formulas)
}

return renderParagraph(trimmed, formulas: formulas)
```

这种写法非常适合 demo 或产品内定制场景。

你可以很轻松地加新规则，例如：

```swift
if trimmed.hasPrefix("::: warning") {
    return renderWarningBlock(trimmed)
}
```

这就是自定义渲染器最大的价值：产品想要什么语法，就加什么语法。

---

## 四、标题渲染

标题渲染逻辑一般包括两步：

1. 去掉 Markdown 标记，比如 `##`
2. 应用自定义字号和字体

示例：

```swift
private static func renderHeading(
    _ text: String,
    level: Int,
    formulas: [String: LaTeXFormula]
) -> AttributedString {
    var content = text.trimmingCharacters(in: .whitespaces)

    let prefix = String(repeating: "#", count: level)
    if content.hasPrefix(prefix) {
        content = String(content.dropFirst(level))
            .trimmingCharacters(in: .whitespaces)
    }

    let attr = parseInlineMarkdown(content, formulas: formulas)

    var styled = AttributedString()
    for run in attr.runs {
        var runAttr = AttributedString(attr[run.range])
        runAttr.font = .misans(.semibold, size: fontSize)
        runAttr.foregroundColor = .white
        styled.append(runAttr)
    }

    return styled
}
```

这样可以完全控制不同级别标题的字号、字重和颜色。

---

## 五、列表渲染

无序列表可以通过前缀判断：

```swift
- item
* item
+ item
```

渲染时自己插入项目符号：

```swift
var bullet = AttributedString("• ")
bullet.foregroundColor = .white
bullet.font = .misans(.medium, size: 16)

result.append(bullet)
result.append(itemContent)
```

有序列表则用正则识别：

```swift
let pattern = "^(\\d+)[.)]\\s"
```

这里有个细节：`NSRegularExpression` 返回的是 `NSRange`，而 Swift String 不能直接用整数下标切片，需要转成 `String.Index`：

```swift
let matchRange = Range(match.range, in: trimmed)
let afterNumber = String(trimmed[matchRange.upperBound...])
```

否则在新版本 Swift 里容易直接编译失败。

---

## 六、代码块与表格

代码块可以先去掉前后的 ```，再应用等宽字体和背景色：

```swift
var codeAttr = AttributedString(codeContent)
codeAttr.font = .misans(.medium, size: 14)
codeAttr.foregroundColor = .gray
codeAttr.backgroundColor = .gray.opacity(0.1)
```

表格交给 `swift-markdown` 识别行、列和对齐方式。[MarkdownTableParser](MarkdownDemo/MarkdownDemo/MarkdownTableParser.swift) 按单元格的源码范围提取内容，保留链接、加粗和行内代码。单元格内的竖线写作 `\|`，例如 `String \| null`，不会把后面的列挤走。

macOS 和 iPhone 预览共用 [MarkdownTableView](MarkdownDemo/MarkdownDemo/MarkdownTableView.swift) 绘制表格。需要 `AttributedString` 时，文本渲染器用同一份表格数据绘制字符边框。

---

## 七、LaTeX 公式支持

这次 demo 里还加入了类 LaTeX 公式支持。

支持几种常见写法：

```latex
\(E = mc^2\)
```

```latex
\[
330 \text{kcal} + 10 \text{kcal} = 340 \text{kcal}
\]
```

```latex
$$
\frac{1}{2} + \frac{1}{3} = \frac{5}{6}
$$
```

实现思路是：

1. 预处理 Markdown
2. 把公式替换成安全占位符
3. 正常走 Markdown 渲染
4. 最后把占位符替换成公式文本

注意，占位符不要写成：

```text
[[LATEX_0]]
```

因为它很容易被 Markdown 解析器当成链接或特殊 bracket 语法处理。

更安全的是使用纯文本 token，例如：

```text
LATEXFORMULATOKEN0END
```

LaTeX 内容再做简单转换：

```swift
\text{kcal}  -> kcal
\frac{1}{2}  -> 1⁄2
\sqrt{x}     -> √(x)
\pm          -> ±
\theta       -> θ
x^2          -> x²
x_i          -> xᵢ
```

这不是完整 LaTeX 引擎，但对很多产品里的“数学表达式展示”已经足够。

如果你需要真正的公式排版，比如分式上下结构、根号拉伸、矩阵、对齐公式，建议后续接入 KaTeX/MathJax 渲染图片，或者使用 WebView/第三方公式渲染方案。

---

## 八、资源文件加载的小坑

这个 demo 还有一个很典型的坑：Markdown 测试文件放在工程目录里，但运行时不一定保持原来的目录结构。

比如源文件是：

```text
Resources/TestCases/Special/05_数学公式.md
```

但 Xcode 打包后可能被拷贝到 app bundle 根目录：

```text
Mano.app/05_数学公式.md
```

所以加载逻辑不能只找：

```text
TestCases/Special
Resources/TestCases/Special
```

还需要递归扫描 bundle 里的 `.md` 文件，并从 front matter 读取分类：

```yaml
---
title: "数学公式"
description: "测试数学公式格式化"
category: "special"
---
```

这样无论 Xcode 怎么拷资源，都能正常加载。

---

## 九、SwiftUI 状态更新注意点

还有一个小问题：

```swift
private var renderedContent: AttributedString {
    if let cached = renderedText {
        return cached
    }
    let result = MarkdownRenderer.render(markdown: testCase.markdown)
    renderedText = result
    return result
}
```

这种写法会在 View 更新过程中修改 `@State`，触发：

```text
Modifying state during view update, this will cause undefined behavior.
```

更稳妥的方式是 computed property 里不要写状态：

```swift
private var renderedContent: AttributedString {
    MarkdownRenderer.render(markdown: testCase.markdown)
}
```

如果后续渲染成本变高，可以改成 `task`、`onAppear` 或者 ViewModel 缓存。

---

## 十、适合自定义渲染的场景

这个 demo 的方案适合：

- 文档内容来源可控
- Markdown 语法范围可控
- UI 样式高度定制
- 需要支持少量自定义语法
- 需要和产品设计深度融合

不太适合：

- 完整 GitHub Flavored Markdown
- 复杂 HTML 混排
- 图片、脚注、TOC、任务列表全量支持
- 高精度数学公式排版
- 大文档高性能滚动排版

如果只是展示普通 Markdown 文档，用成熟库更划算。

如果产品希望 Markdown 渲染长得“像自己家的东西”，那就可以沿着这个 demo 的方向继续魔改。

---

## 总结

iOS 上做自定义 Markdown 渲染，可以不用一上来就写完整 parser。

一个实用的中间方案是：

- block 自己解析
- inline 使用 `AttributedString(markdown:)`
- 特殊语法通过预处理解决
- 最终统一输出 `AttributedString` 或 SwiftUI View

这套方案的优势是灵活、轻量、好改。

对于自定义需求不高的项目，优先选择 `swift-markdown-ui` 这类成熟库。  
对于自定义需求很高的项目，可以参考这个 demo，从标题、列表、代码块、表格、公式这些核心能力开始，一点点把 Markdown 渲染器改造成适合自己产品的版本。

---

## macOS 文档编辑

macOS 版本使用系统文档窗口管理 Markdown 文件：

- 通过 `文件 > 打开` 或工具栏打开按钮打开现有 `.md`、`.markdown` 和纯文本文件。
- 使用 `Command-S` 保存，或通过 `文件 > 另存为` 保存副本。
- 每个文档由系统独立管理。从工作区打开新文档时，优先使用原生标签页；关闭未保存文档时，由系统显示确认提示。
- iPhone 版本仍以 Markdown 渲染示例列表作为入口。

### 编辑体验

- 源码区使用深灰底与浅色文字；预览默认浅色，可通过工具栏的太阳 / 月亮按钮切换，选择会保留。
- 正文与列表的预览行间距增加 4pt，表格、代码块与 Mermaid 图表保持独立排版。
- 围栏代码块使用明显的深色背景、语言标签与复制按钮。复制保留原始缩进和换行，成功后短暂显示对勾；macOS 与 iPhone 共用该组件。

- 工具栏提供 Edit、Split、Read 三种模式，分别显示源码、左右双栏和阅读预览。切换模式保留源码编辑器的光标与撤销历史。
- `Command-F` 打开原生查找栏，`Command-Shift-H` 打开替换栏，也可使用工具栏的查找和替换按钮。阅读模式下查找会切回双栏，在源码中检索。
- 查找栏支持逐项定位、替换和全部替换；编辑及替换可使用 `Command-Z` 撤销。
- 底部统计全文源码的词数、字符数、行数。词数使用系统分词（中文按词组识别）；字符数包含空白、换行与 Markdown 标记，复合 Emoji 计为一个字符；空文档为零行，末尾换行计入新的空行。

## 发布流程（macOS DMG）

稳定节点才打包发布，不为每次 commit 生成安装包。

工程的 Debug / Release 版本、发布 tag（vX.Y.Z）与 DMG 内应用版本必须一致，脚本会检查。正式包要求干净工作区及当前提交上的匹配 tag，构建号使用提交计数。版本变更记录见 [CHANGELOG.md](CHANGELOG.md)。

安装时把 DMG 中的 Mano 拖入“应用程序”。应用声明支持 .md、.markdown，可在 Finder 的“打开方式”中选择 Mano；不会主动替换现有默认程序。首次安装后可启动一次应用再检查菜单。是否实际出现在菜单中需在安装环境验证，不能仅凭 plist 检查认定。

### 一次性配置

1. 钥匙串中已安装 **Developer ID Application** 证书（脚本会自动探测）。
2. 配置 notarytool 公证凭证（Apple ID 需开启 app-specific password）：

   ```bash
   xcrun notarytool store-credentials notarytool \
     --apple-id "you@example.com" \
     --team-id "TEAMID" \
     --password "app-specific-password"
   ```

### 发版步骤

```bash
# 1. 合并代码到 main 后打 tag（X.Y.Z 遵循语义化版本）
git tag -a v0.0.4 -m "Mano 0.0.4：新增文件夹工作区，改进表格解析和编辑响应"

# 2. 出包：自动构建 Release → Developer ID 签名 → 打 DMG → 公证 → 装订票据
./scripts/release.sh
# 3. 签名、公证、安装验证通过后，再推送版本 tag
git push --atomic origin main v0.0.4
```

产物：`dist/Mano-V0.0.4-<YYYYMMDD>.dmg`（日期为构建当天，同一天重复出包同名覆盖；DMG 内含 app 与 `/Applications` 拖拽快捷方式）。

本地验证打包流程可跳过公证（产物不可对外分发，Gatekeeper 会拦截）：

```bash
./scripts/release.sh 0.0.4 --skip-notarize
```

发布到 GitHub Releases（可选，手动执行）：

```bash
gh release create v0.0.4 dist/Mano-V0.0.4-YYYYMMDD.dmg --verify-tag --latest --title "Mano v0.0.4" --notes-from-tag
```

预览包文件名带 -unnotarized，仍有 Developer ID 签名，但未经公证，不能作为正式包发布。缺少公证凭证时先完成上面的一次性配置，或通过 NOTARY_KEYCHAIN_PROFILE 指定已有 profile。发布命令中的日期需替换为实际产物日期，不使用会混入预览包的通配符。

> 说明：`build/`、`dist/`、`*.dmg` 均已在 `.gitignore` 中忽略；签名身份可用 `SIGN_IDENTITY` 环境变量覆盖，公证 profile 名可用 `NOTARY_KEYCHAIN_PROFILE` 覆盖。
