# 妙贴 代码规范铁律

> 本文档是妙贴项目的强制性编码标准。所有代码提交必须符合本规范，PR 审查以本规范为准。

---

## 目录

1. [架构与目录](#1-架构与目录)
2. [命名规范](#2-命名规范)
3. [代码格式](#3-代码格式)
4. [注释与文档](#4-注释与文档)
5. [访问控制](#5-访问控制)
6. [内存管理](#6-内存管理)
7. [SwiftUI 规范](#7-swiftui-规范)
8. [并发安全](#8-并发安全)
9. [错误处理](#9-错误处理)
10. [审查清单](#10-审查清单)

---

## 1. 架构与目录

### 1.1 分层依赖方向

```
App → Panel → Services → Models
                 ↑
             Preview / Cards / QuickActions
```

- **单向依赖**：上层可引用下层，下层禁止引用上层
- Models 零 UI 依赖（`ClipboardItem`、`ClipboardContentType` 只 import `Foundation`/`AppKit`）
- Services 层可引用 Models，禁止引用 View 层
- View 层（Panel、Preview、Cards）可引用 Models + Services

### 1.2 目录结构

```
Sources/MiaoTie/
├── App/                    # 应用入口、AppDelegate
├── Clipboard/
│   ├── Models/             # ClipboardItem, ClipboardContentType
│   ├── Services/           # ClipboardManager, PreviewContentLoader
│   ├── Panel/              # ClipboardPanel (NSPanel + SwiftUI)
│   ├── Preview/            # WebPreviewView, Model3DView, AddressMapView
│   └── Cards/              # ClipboardCardView
├── DesignSystem/           # 全局设计令牌 (DesignSystem)
├── MenuBar/
├── QuickActions/
├── Settings/
├── Utils/
└── Resources/              # Assets.xcassets, Localizable.strings
```

### 1.3 文件大小硬限

| 指标 | 警告 | 硬限 |
|------|------|------|
| 单文件行数 | 400 | 500 |
| 单类型行数 | 300 | 400 |
| 单函数体行数 | 30 | 50 |

超过硬限必须拆分。SwiftLint 会自动检查。

---

## 2. 命名规范

### 2.1 类型命名

| 类别 | 风格 | 示例 |
|------|------|------|
| Class / Struct / Enum | PascalCase | `ClipboardItem`, `WebPreviewState` |
| Protocol | PascalCase | `NSViewRepresentable` |
| Extension | 同基类型风格 | `private extension Bundle` |

### 2.2 变量与属性命名

| 类别 | 风格 | 示例 |
|------|------|------|
| 属性 / 局部变量 | lowerCamelCase | `clipCount`, `pageTitle` |
| 常量 (let) | lowerCamelCase | `animationDuration` |
| 布尔属性 | `is` / `has` / `can` / `should` 前缀 | `isFetchingMetadata`, `hasImageData` |
| Enum case | lowerCamelCase | `.text`, `.url`, `.model3d` |
| 私有属性 | 同上 + `private` 修饰 | `private var metadataTask` |

### 2.3 函数命名

- **动词开头**：`fetchMetadata(for:)`, `detectAddress(from:)`, `loadImage(for:data:)`
- **回调/事件**：`on` + 动词 — `onSelectAndPaste`, `onCopy`
- **布尔返回**：`is` / `has` / `can` / `should` 前缀
- **参数标签**：使用介词 — `from:`, `for:`, `with:`, `in:`

```swift
// ✅ 正确
func fetchMetadata(for urlString: String)
func detect(from content: String) -> ClipboardContentType

// ❌ 错误
func get(url: String)
func detectType(content: String)
```

### 2.4 禁止的命名

- 禁止单字母变量（`i`, `j`, `k` 除外，用于循环）
- 禁止缩写（`btn` → `button`, `img` → `image`, `vm` → `viewModel`）
- 禁止在名字中重复类型信息（`imageView: ImageView` → `image: ImageView`）

---

## 3. 代码格式

### 3.1 缩进与空格

- **4 空格缩进**（禁止 Tab）
- 冒号前无空格，冒号后有空格：`func load(url: String)`
- 逗号后有空格：`[.text, .url, .image]`
- 大括号前有空格：`if condition {`
- 返回箭头两侧有空格：`-> some View`

### 3.2 大括号风格

**K&R 风格** —

```swift
// ✅ 正确
class ClipboardManager: ObservableObject {
    func load() {
        if condition {
            handle()
        }
    }
}

// ❌ 错误 — Allman 风格
class ClipboardManager: ObservableObject
{
    func load()
    {
    }
}
```

### 3.3 行宽

- 警告：120 字符
- 硬限：150 字符
- 超长行优先在参数处换行，对齐到冒号位置：

```swift
let request = URLRequest(url: url,
                         cachePolicy: .reloadIgnoringLocalCacheData,
                         timeoutInterval: 30)
```

### 3.4 Import 排序

- 按字母序排列
- 无空行分隔
- 系统框架在前，第三方在后（本项目无第三方依赖）

```swift
import AppKit
import CoreLocation
import MapKit
import PDFKit
import SceneKit
import SwiftUI
```

### 3.5 空行规则

- 类型定义内部，属性与方法之间空 1 行
- 方法之间空 1 行
- MARK 注释前空 1 行（文件首个 MARK 除外）
- 文件末尾保留 1 个空行
- 禁止连续 2 个以上空行

---

## 4. 注释与文档

### 4.1 MARK 注释

**必须使用** `// MARK: - 标题` 格式（单横杠 + 空格）：

```swift
// ✅ 正确
// MARK: - Preview Content — URL (Web Page)
// MARK: - Clipboard Item
// MARK: - Display Properties

// ❌ 错误
// MARK:- 没空格
// MARK: 标题  // 缺少横杠
```

### 4.2 文档注释

- **公开 API**（`public` / `internal` 方法）：必须 `///`
- **私有方法**：推荐 `///`，允许行内注释 `//`
- **禁止注释掉的代码**：删除而非注释

```swift
/// Thread-safe cache for decoded NSImages.
/// Uses NSLock for concurrent read/write protection.
final class ImageDecodeCache {
    /// Returns a cached image synchronously, or decodes and caches it.
    func image(for id: UUID, data: Data) -> NSImage? { ... }

    // Evict expired entries on memory pressure
    private func evict() { ... }
}
```

### 4.3 禁止的注释

- 禁止 `// TODO:` — 改为 Issue 跟踪（SwiftLint 已禁用 todo 规则的警告）
- 禁止注释掉的代码块
- 禁止无意义的分隔注释（`// ==========》`）

---

## 5. 访问控制

### 5.1 铁律

| 规则 | 说明 |
|------|------|
| `@Published` 必须加 `private(set)` | 外部只读，仅类内部可写 |
| 内部辅助方法必须 `private` | 不对外暴露的实现细节 |
| 嵌套类型默认 `private` | 仅在宿主类型内部使用的 enum/struct |
| 顶层类型省略 `internal` | 默认即 internal，不必显式写出 |

```swift
// ✅ 正确
final class WebPreviewState: ObservableObject {
    @Published private(set) var pageTitle: String?
    @Published private(set) var isFetchingMetadata = false
    @Published private(set) var fetchFailed = false

    private var metadataTask: Task<Void, Never>?
}

// ❌ 错误 — @Published 没有 private(set)
final class WebPreviewState: ObservableObject {
    @Published var pageTitle: String?        // 外部可直接赋值！
    @Published var isFetchingMetadata = false  // 同上！
}
```

### 5.2 Extension 访问控制

- 文件级私有扩展：`private extension` — 仅在当前文件可见
- 对外扩展不加 `private`，但方法加 `internal`（可省略）

```swift
// ✅ 正确 — 文件内辅助
private extension Bundle {
    var appName: String { ... }
}
```

---

## 6. 内存管理

### 6.1 闭包捕获

**所有逃逸闭包必须 `[weak self]`**：

```swift
// ✅ 正确
metadataTask = Task { [weak self] in
    guard let self else { return }
    // ...
    await MainActor.run { [weak self] in
        self?.pageTitle = title
        self?.isFetchingMetadata = false
    }
}

// ❌ 错误 — 强引用循环风险
metadataTask = Task {
    // self 被强引用
    await MainActor.run {
        self.pageTitle = title  // 如果 Task 持有 self，循环！
    }
}
```

### 6.2 guard let self 解包

`[weak self]` 后必须使用 `guard let self` 解包，不用 `self?.` 链式调用（除 MainActor.run 内部）：

```swift
// ✅ 正确 — 尽早退出
Task { [weak self] in
    guard let self else { return }
    let result = self.process()  // self 已强引用，安全使用
}

// ❌ 错误 — 每个 self?. 都可能 nil，逻辑不清晰
Task { [weak self] in
    self?.step1()
    self?.step2()  // 如果 step1 时 self 已释放，step2 不会执行
}
```

### 6.3 deinit 清理清单

所有持有资源（Task、Timer、Notification Observer）的类型必须有 `deinit`：

```swift
final class WebPreviewState: ObservableObject {
    private var metadataTask: Task<Void, Never>?

    deinit {
        metadataTask?.cancel()
    }
}

final class ClipboardManager: ObservableObject {
    private var timer: Timer?

    deinit {
        timer?.invalidate()
        NotificationCenter.default.removeObserver(self)
    }
}
```

### 6.4 Task 取消检查

长时间运行的 Task 必须检查取消状态：

```swift
Task { [weak self] in
    guard let self else { return }
    let data = try await self.fetch()
    guard !Task.isCancelled else { return }  // ← 必须检查
    await MainActor.run { [weak self] in
        self?.update(data)
    }
}
```

### 6.5 NSLock 模式

使用 `NSLock` 时必须用 `defer` 确保解锁：

```swift
// ✅ 正确
private let lock = NSLock()

func image(for id: UUID) -> NSImage? {
    lock.lock()
    defer { lock.unlock() }
    return store[id]
}

// ❌ 错误 — 异常路径可能跳过 unlock
func image(for id: UUID) -> NSImage? {
    lock.lock()
    guard let image = store[id] else {
        return nil   // 忘记 unlock！
    }
    lock.unlock()
    return image
}
```

---

## 7. SwiftUI 规范

### 7.1 View 职责

- **View 不写业务逻辑** — 逻辑放入 Service 或 ViewModel
- **View 只做布局 + 绑定** — 数据来自 `@StateObject` / `@ObservedObject`
- 条件渲染逻辑可放在 View 中，但复杂判断应抽取为计算属性

### 7.2 body 拆分

`body` 超过 **30 行** 必须拆分为 `private func` 子视图：

```swift
// ✅ 正确
var body: some View {
    VStack(spacing: 0) {
        headerSection
        contentSection
        footerSection
    }
}

private var headerSection: some View { ... }
private var contentSection: some View { ... }
private var footerSection: some View { ... }
```

### 7.3 属性包装器选择

| 包装器 | 使用场景 | 所有权 |
|--------|---------|--------|
| `@State` | View 本地简单值 | View 拥有 |
| `@StateObject` | View 创建并拥有 ObservableObject | View 拥有 |
| `@ObservedObject` | 外部传入的 ObservableObject | 外部拥有 |
| `@EnvironmentObject` | 环境注入的 ObservableObject | 环境拥有 |
| `@Binding` | 双向绑定到父 View 的值 | 父拥有 |

### 7.4 NSViewRepresentable 规范

- 必须实现 `Coordinator` 处理 delegate
- `makeNSView` 只做初始化 + 配置
- `updateNSView` 只处理数据变更更新

```swift
struct WebPreviewView: NSViewRepresentable {
    let urlString: String

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        guard let url = URL(string: urlString),
              webView.url?.absoluteString != url.absoluteString else { return }
        webView.load(URLRequest(url: url))
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    class Coordinator: NSObject, WKNavigationDelegate { ... }
}
```

---

## 8. 并发安全

### 8.1 线程安全策略

| 场景 | 方案 |
|------|------|
| 简单属性保护 | `NSLock` + `defer` |
| 异步数据获取 | `async/await` + `Task` |
| 后台计算 | `Task.detached` |
| UI 更新 | `MainActor.run` |

### 8.2 主线程 UI 更新

**所有 UI 状态变更必须在主线程**：

```swift
// ✅ 正确
await MainActor.run { [weak self] in
    self?.pageTitle = title
    self?.isFetchingMetadata = false
}

// ❌ 错误 — 后台线程直接修改 @Published
Task.detached {
    self.pageTitle = title  // UI 更新在非主线程！
}
```

### 8.3 async/await 优先

优先使用 `async/await`，而非闭包回调：

```swift
// ✅ 正确
let (data, _) = try await URLSession.shared.data(from: url)

// ❌ 错误 — 回调地狱
URLSession.shared.dataTask(with: url) { data, _, _ in
    DispatchQueue.main.async {
        self.pageTitle = ...
    }
}.resume()
```

---

## 9. 错误处理

### 9.1 禁止空 catch

```swift
// ✅ 正确 — 至少记录错误
do {
    let data = try JSONEncoder().encode(items)
    try data.write(to: fileURL)
} catch {
    print("Failed to save clipboard items: \(error)")
}

// ❌ 错误 — 静默吞掉错误
do {
    let data = try JSONEncoder().encode(items)
    try data.write(to: fileURL)
} catch { }
```

### 9.2 谨慎使用 try?

仅当错误不影响业务流程时使用 `try?`：

```swift
// ✅ 可接受 — 缓存失败不影响主流程
let decoded = try? JSONDecoder().decode([ClipboardItem].self, from: data)

// ❌ 错误 — 关键业务不能静默失败
let user = try? fetchUser()  // 用户数据丢失了但没人知道！
```

### 9.3 自定义 Error 枚举

业务错误使用自定义枚举：

```swift
enum ClipboardError: LocalizedError {
    case pasteboardUnavailable
    case encodingFailed
    case invalidURL(String)

    var errorDescription: String? {
        switch self {
        case .pasteboardUnavailable:
            return "系统剪贴板不可用"
        case .encodingFailed:
            return "数据编码失败"
        case .invalidURL(let url):
            return "无效的 URL: \(url)"
        }
    }
}
```

---

## 10. 审查清单

每次代码提交前，逐项检查：

### 命名
- [ ] 类型名 PascalCase
- [ ] 变量/函数 lowerCamelCase
- [ ] 布尔属性 `is`/`has`/`can`/`should` 前缀
- [ ] 函数名动词开头，参数标签使用介词
- [ ] 无缩写、无重复类型信息

### 格式
- [ ] 4 空格缩进
- [ ] K&R 大括号风格
- [ ] 行宽 ≤ 120 字符（硬限 150）
- [ ] Import 字母序
- [ ] MARK 注释使用 `// MARK: - 标题`

### 注释
- [ ] 公开 API 有 `///` 文档注释
- [ ] 无注释掉的代码
- [ ] MARK 分隔各区域

### 访问控制
- [ ] `@Published` 加 `private(set)`
- [ ] 内部方法加 `private`
- [ ] 嵌套类型加 `private`

### 内存
- [ ] 逃逸闭包使用 `[weak self]`
- [ ] `guard let self` 解包（非 `self?.` 链）
- [ ] `deinit` 清理 Task / Timer / Observer
- [ ] 长时间 Task 检查 `Task.isCancelled`
- [ ] NSLock 使用 `defer { lock.unlock() }`

### SwiftUI
- [ ] View 无业务逻辑
- [ ] body ≤ 30 行，否则拆分子视图
- [ ] 属性包装器选择正确
- [ ] `@StateObject` 用于 View 创建，`@ObservedObject` 用于外部传入

### 并发
- [ ] UI 更新在 `MainActor.run` 中
- [ ] 优先 `async/await` 而非回调
- [ ] 共享状态有线程安全保护

### 错误处理
- [ ] 无空 `catch { }`
- [ ] `try?` 仅用于非关键路径
- [ ] 业务错误使用自定义 Error 枚举

### 架构
- [ ] 文件行数 ≤ 400（硬限 500）
- [ ] 依赖方向正确（上层 → 下层）
- [ ] Models 零 UI 依赖

---

> **执行工具**：`make lint` 检查规范，`make lint-fix` 自动修复格式问题。

---

## 11. UI 设计系统铁律

> **本节是强制性 UI 规范。所有页面的视觉风格必须统一遵循，禁止使用系统默认原生颜色。**

### 11.1 全局颜色令牌

所有颜色必须通过 `DesignSystem` 或 `acmeGradient` 引用，**禁止**使用系统原生 accent 色：

| 令牌 | 用途 | ❌ 禁止使用 |
|------|------|------------|
| `DesignSystem.accent` | SwiftUI 主色调 | `Color.accentColor` |
| `DesignSystem.accentNS` | AppKit 主色调 | `NSColor.controlAccentColor` |
| `acmeGradient` | 选中态/激活态背景 | 系统渐变 / 纯色 |
| `appIconGradient` | 应用图标底色 | 其他渐变色 |

```swift
// ✅ 正确
.foregroundColor(DesignSystem.accent)
.foregroundColor(isActive ? .white : .secondary.opacity(0.55))

// ❌ 错误
.foregroundColor(.accentColor)
.accentColor(.blue)
```

```swift
// ✅ 正确 — AppKit 层
layer?.borderColor = DesignSystem.accentNS.withAlphaComponent(0.7).cgColor

// ❌ 错误
layer?.borderColor = NSColor.controlAccentColor.cgColor
```

### 11.2 acmeGradient（蓝紫渐变）

```swift
let acmeGradient = LinearGradient(
    colors: [
        Color(NSColor(calibratedRed: 0.35, green: 0.45, blue: 0.95, alpha: 1)),
        Color(NSColor(calibratedRed: 0.60, green: 0.35, blue: 0.95, alpha: 1)),
    ],
    startPoint: .topLeading,
    endPoint: .bottomTrailing
)
```

**使用场景**：分类胶囊选中态、日期芯片选中态、来源 App 芯片选中态
**附加效果**：选中态组件需叠加白色内描边 + 蓝紫投影：

```swift
ZStack {
    Capsule().fill(acmeGradient)
    Capsule().inset(by: 0.5).stroke(.white.opacity(0.15), lineWidth: 0.5)
}
.shadow(color: Color(NSColor(calibratedRed: 0.4, green: 0.45, blue: 0.95, alpha: 0.35)),
        radius: 8, x: 0, y: 3)
```

### 11.3 玻璃背景（Glass Background）

所有页面背景使用统一的 4 层玻璃结构，禁止单独自定义：

```swift
private var glassBackground: some View {
    ZStack {
        // Layer 1: 毛玻璃底色
        RoundedRectangle(cornerRadius: 22, style: .continuous)
            .fill(.ultraThinMaterial)
            .shadow(color: .black.opacity(0.22), radius: 45, x: 0, y: 18)
            .shadow(color: .black.opacity(0.10), radius: 8, x: 0, y: 4)

        // Layer 2: 顶部高光渐变
        RoundedRectangle(cornerRadius: 22, style: .continuous)
            .fill(
                LinearGradient(
                    stops: [
                        .init(color: .white.opacity(0.10), location: 0),
                        .init(color: .white.opacity(0.03), location: 0.30),
                        .init(color: .clear, location: 1),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )

        // Layer 3: 蓝紫渐变边框
        RoundedRectangle(cornerRadius: 22, style: .continuous)
            .strokeBorder(borderGradient, lineWidth: 0.8)
            .opacity(0.75)

        // Layer 4: 白色内描边
        RoundedRectangle(cornerRadius: 22, style: .continuous)
            .inset(by: 1)
            .stroke(.white.opacity(0.10), lineWidth: 0.5)
    }
}

private var borderGradient: LinearGradient {
    LinearGradient(
        colors: [
            Color(NSColor(calibratedRed: 0.4, green: 0.5, blue: 1.0, alpha: 0.45)),
            Color(NSColor(calibratedRed: 0.7, green: 0.4, blue: 1.0, alpha: 0.30)),
            Color(NSColor(calibratedRed: 0.4, green: 0.6, blue: 1.0, alpha: 0.40)),
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}
```

**铁律**：
- **禁止**在 `glassBackground` 上添加 `.padding()`——背景必须紧贴窗口边缘
- **圆角**：始终 `22, style: .continuous`
- **材质**：始终 `.ultraThinMaterial`

### 11.4 页面头部（Header）

每个页面必须有标题头部，格式统一：

```swift
private var headerView: some View {
    HStack(spacing: 12) {
        appIconView                          // 32×32 App 图标 + 渐变底色
        VStack(alignment: .leading, spacing: 1) {
            Text("页面标题")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(.primary)
            Text("副标题说明")
                .font(.system(size: 10.5))
                .foregroundColor(.secondary.opacity(0.6))
        }
        Spacer()
    }
    .padding(.horizontal, 28)
    .padding(.top, 28)
    .padding(.bottom, 14)
}
```

| 元素 | 字体 | 颜色 |
|------|------|------|
| 标题 | 15pt bold | `.primary` |
| 副标题 | 10.5pt regular | `.secondary.opacity(0.6)` |
| 图标 | 32×32 圆角 10 | `appIconGradient` 或 `acmeGradient` |

### 11.5 清单

每次提交 UI 代码前，逐项检查：

- [ ] 无 `.accentColor` / `NSColor.controlAccentColor` 引用
- [ ] 选中态/激活态使用 `acmeGradient` + 内描边 + 投影
- [ ] 背景使用标准 4 层 `glassBackground`，无自定义
- [ ] 背景无 `.padding()`，紧贴窗口边缘
- [ ] 圆角统一 `22, style: .continuous`
- [ ] 有标题头部（15pt bold + 10.5pt 副标题）
- [ ] 颜色通过 `DesignSystem` 令牌引用
