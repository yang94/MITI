# 妙贴 (MiaoTie)

> macOS 菜单栏剪贴板管理器 — 双击 Ctrl 呼出，玻璃质感灵动板，智能内容识别与预览。

---

## 目录

- [功能特性](#功能特性)
- [项目结构](#项目结构)
- [架构设计](#架构设计)
- [关键模块](#关键模块)
  - [剪贴板管理](#剪贴板管理)
  - [主面板 (Clipboard Panel)](#主面板-clipboard-panel)
  - [复制提示条 (Copy Pill)](#复制提示条-copy-pill)
  - [快捷操作 (Quick Actions)](#快捷操作-quick-actions)
  - [设置 (Settings)](#设置-settings)
- [内容类型与预览](#内容类型与预览)
- [技术栈](#技术栈)
- [构建与运行](#构建与运行)
- [编码规范](#编码规范)

---

## 功能特性

### 核心功能

| 功能 | 描述 |
|------|------|
| **剪贴板历史** | 自动记录剪贴板内容，支持文本、图片、文件等多种类型 |
| **双击 Ctrl 唤醒** | 通过 CGEvent Tap 监听全局键盘事件，快速呼出面板 |
| **Dynamic Island 提示** | 复制新内容时，屏幕中央弹出灵动岛风格的复制提示条 |
| **智能分类过滤** | 全部 / 文本 / 图片 / 文件 / 链接 / 彩色 / 联系人 七种分类 |
| **全文搜索** | 实时搜索剪贴板历史，高亮匹配内容 |
| **来源追溯** | 显示每条内容的来源应用及图标 |

### 预览功能

| 类型 | 预览方式 |
|------|----------|
| **图片** | 原图显示 + AI 分析（二维码识别、OCR 文字提取、Exif 描述、尺寸） |
| **代码** | highlight.js 语法高亮（支持 Swift、Python、JS、Shell 等），带行号，可滚动 |
| **Markdown** | 渲染为富文本预览 |
| **URL** | 网页缩略图 + 标题 + 描述元数据抓取 |
| **文件** | 根据类型分发：PDF 缩略图 / 3D 模型 SceneKit 预览 / 地址地图预览 |
| **地址** | MapKit 地图标注 + 反向地理编码 |
| **联系人** | 结构化展示姓名、电话、邮箱、地址 |
| **颜色** | 色块预览 + Hex / RGB / HSL 色值 |

### 快捷操作工具

| 工具 | 功能 |
|------|------|
| **计算器** | 内联表达式计算 |
| **取色器** | 屏幕任意位置取色，自动复制色值 |
| **二维码** | 输入文本生成二维码图片 |
| **便签** | 临时记事贴 |
| **截图** | 区域截图 + 标注编辑（箭头、矩形、文字等） |
| **翻译** | 文本翻译 |

---

## 项目结构

```
MiaoTie/
├── README.md
├── CODING_STANDARDS.md                 # 编码规范
├── Makefile                            # 构建 / 运行 / 安装 / 打包
├── Package.swift                       # SPM 包定义 (macOS 14+)
├── project.yml                         # XcodeGen 项目配置
├── .swiftlint.yml                      # SwiftLint 规则
│
├── Resources/                          # 应用级资源
│   ├── Info.plist                      # LSUIElement=YES (无 Dock 图标)
│   ├── MiaoTie.entitlements            # Hardened Runtime 权限
│   └── AppIcon.icns / AppIcon.iconset/ # 应用图标
│
└── Sources/MiaoTie/
    ├── App/
    │   ├── main.swift                  # 应用入口
    │   └── AppDelegate.swift           # 生命周期 & 全局协调 (事件监听/面板管理)
    │
    ├── Clipboard/
    │   ├── Models/
    │   │   ├── ClipboardItem.swift     # 剪贴板数据模型 + ImageDecodeCache
    │   │   ├── ClipboardContentType.swift  # 内容类型枚举 + 自动检测
    │   │   ├── CachedFileInfo.swift    # 文件元数据缓存
    │   │   ├── ContactInfo.swift       # 联系人结构体 + vCard 解析
    │   │   ├── FilterGroup.swift       # 分类过滤组定义
    │   │   ├── ImageAnalysisResult.swift   # 图片分析结果模型
    │   │   └── SearchFilter.swift      # 搜索过滤器状态
    │   │
    │   ├── Services/
    │   │   ├── ClipboardManager.swift  # NSPasteboard 轮询 + 历史持久化
    │   │   ├── SearchService.swift     # 全文搜索 + 来源应用解析
    │   │   ├── ContactDetectionService.swift  # 联系人信息检测
    │   │   ├── ImageAnalyzer.swift     # 图片分析 (QR/OCR/元数据)
    │   │   ├── PreviewContentLoader.swift     # 文件/URL 预览异步加载
    │   │   └── SourceAppIconCache.swift       # 来源应用图标缓存
    │   │
    │   ├── Panel/
    │   │   ├── ClipboardPanel.swift    # ⭐ 主面板 (NSPanel + SwiftUI, 2473行)
    │   │   └── CopyPillPanel.swift     # 复制提示浮动条
    │   │
    │   ├── Preview/
    │   │   ├── CodeHighlightView.swift     # highlight.js 代码高亮预览
    │   │   ├── MarkdownPreviewView.swift   # Markdown 富文本预览
    │   │   ├── WebPreviewView.swift        # URL 网页预览 (WKWebView)
    │   │   ├── ImageInsightView.swift      # 图片分析结果面板
    │   │   ├── Model3DView.swift           # 3D 模型 SceneKit 预览
    │   │   ├── AddressMapView.swift        # 地址 MapKit 预览
    │   │   └── PreviewHelpers.swift        # 预览辅助工具函数
    │   │
    │   ├── Cards/
    │   │   ├── ClipboardCardView.swift     # 列表项卡片
    │   │   ├── ClipboardCollection.swift   # NSCollectionView 高性能列表
    │   │   └── ContactCardView.swift       # 联系人卡片
    │   │
    │   ├── QuickActions/
    │   │   ├── QuickActionsPanel.swift     # 快捷操作面板窗口
    │   │   ├── QuickActionsView.swift      # 快捷操作主视图
    │   │   ├── CalculatorToolView.swift    # 计算器
    │   │   ├── ColorPickerToolView.swift   # 取色器
    │   │   ├── NotesToolView.swift         # 便签
    │   │   ├── QRToolView.swift            # 二维码生成
    │   │   ├── ScreenshotToolView.swift    # 截图
    │   │   ├── TranslatorToolView.swift    # 翻译
    │   │   └── Screenshot/                 # 截图标注子系统
    │   │       ├── ScreenshotAnnotations.swift
    │   │       ├── ScreenshotEditorPanel.swift
    │   │       └── ScreenshotOverlayController.swift
    │   │
    │   ├── Settings/
    │   │   ├── SettingsManager.swift   # 用户设置持久化 (UserDefaults)
    │   │   ├── SettingsPanel.swift     # 设置窗口
    │   │   └── SettingsView.swift      # 设置 UI
    │   │
    │   ├── DesignSystem/
    │   │   └── DesignSystem.swift      # 全局设计令牌 (颜色/字体/间距/按钮)
    │   │
    │   ├── MenuBar/
    │   │   └── MenuBarController.swift # 菜单栏图标 + 角标 + 菜单
    │   │
    │   └── Resources/                  # 模块内嵌资源
    │       ├── highlight.min.js        # highlight.js (本地化，无网络依赖)
    │       ├── atom-one-dark.min.css   # Atom One Dark 代码主题
    │       └── *.png / *.icns          # UI 图标
```

---

## 架构设计

```
┌─────────────────────────────────────────────────────────┐
│                     AppDelegate                          │
│  • 应用生命周期管理                                       │
│  • CGEvent Tap (双击 Ctrl 检测)                          │
│  • 面板调度 (Clipboard / QuickActions / Settings)         │
│  • 复制提示条触发                                         │
└──────┬───────────┬──────────┬───────────┬────────────────┘
       │           │          │           │
       ▼           ▼          ▼           ▼
  Clipboard   QuickActions  Settings   CopyPill
   Panel        Panel       Panel      Panel
  (NSPanel)   (NSPanel)   (NSPanel)  (NSPanel)
       │           │          │
       ▼           ▼          ▼
  SwiftUI      SwiftUI     SwiftUI
   Views        Views       Views
       │
       ▼
  ┌──────────────────────┐
  │   服务层 (Services)    │
  │  • ClipboardManager   │  ← NSPasteboard 轮询 + UserDefaults 持久化
  │  • SearchService      │  ← 全文检索 + 应用识别
  │  • ImageAnalyzer      │  ← QR/OCR/Exif 分析
  │  • PreviewLoader      │  ← 文件/URL 异步预览
  │  • ContactDetector    │  ← vCard 解析
  └──────────────────────┘
```

### 数据流

```
NSPasteboard ──(0.5s轮询)──▶ ClipboardManager ──▶ [ClipboardItem] 历史列表
                                    │
                          onNewItemDetected
                                    │
                    ┌───────────────┼───────────────┐
                    ▼                               ▼
             CopyPillPanel                  ClipboardPanel
          (灵动岛提示) ──2s──▶ 自动消失       (双击Ctrl呼出)
                                                    │
                                          ┌─────────┴─────────┐
                                          ▼                   ▼
                                    NSCollectionView    预览区 (右侧)
                                    (卡片列表)           图片/代码/文件/URL...
```

### 窗口层级

| 窗口 | 类型 | Level | 说明 |
|------|------|-------|------|
| ClipboardPanel | NSPanel `.borderless` | `.floating` | 主剪贴板面板，玻璃质感，支持动画切换高度 |
| CopyPillPanel | NSPanel `.borderless` | `.floating` | 复制提示条，2秒自动消失 |
| QuickActionsPanel | NSPanel `.titled` | `.floating` | 快捷操作面板 |
| SettingsPanel | NSPanel `.titled` | `.floating` | 设置面板 |

---

## 关键模块

### 剪贴板管理

**`ClipboardManager`** — 单例，核心剪贴板服务：

- `NSPasteboard.general` 轮询（0.5 秒间隔）
- 自动识别内容类型：文本、图片、文件、URL、Markdown、地址、联系人、颜色
- 去重：与上一条内容+类型相同时不重复添加
- 持久化：`UserDefaults` + `Codable` 存储历史列表
- 可配置最大历史条数
- 通过 `NSWorkspace.didActivateApplicationNotification` 追踪来源应用

**`ClipboardContentType`** — 内容类型检测：

| 类型 | 检测方式 |
|------|----------|
| `.text` | 纯文本字符串 |
| `.image` | TIFF/PNG/JPEG 数据 |
| `.file` | 文件路径列表 |
| `.url` | URL 正则匹配 |
| `.markdown` | Markdown 语法检测 |
| `.color` | Hex/RGB/HSB 颜色值 |
| `.address` | 地址模式匹配 |
| `.contact` | vCard / 姓名+电话模式 |
| `.code` | 代码语法特征检测 (.swift/.py/.js 等) |

### 主面板 (Clipboard Panel)

**`ClipboardPanel`** — 应用最复杂的视图（2473 行）：

**布局**：
```
┌──────────────────────────────────────────────────────┐
│  [搜索框]  [全部 ▼]  [来源: ▾]  [设置 ⚙]            │
├────────────────────┬─────────────────────────────────┤
│                    │                                 │
│   卡片列表          │        内容预览区                │
│   (NSCollectionView)│                                 │
│                    │   • 图片 → 原图 + AI分析          │
│   ┌──────────────┐ │   • 代码 → 语法高亮              │
│   │ 项 1         │ │   • Markdown → 渲染预览          │
│   ├──────────────┤ │   • URL → 网页预览               │
│   │ 项 2  [选中] │ │   • 文件 → PDF/3D/地图           │
│   ├──────────────┤ │   • 地址 → 地图标注              │
│   │ 项 3         │ │   • 联系人 → 结构化卡片          │
│   ├──────────────┤ │   • 颜色 → 色块+色值             │
│   │ ...          │ │                                 │
│   └──────────────┘ │                                 │
│                    │                                 │
├────────────────────┴─────────────────────────────────┤
│  [Enter 粘贴] [⌘1-9 快速选择] [←→ 翻页]              │
└──────────────────────────────────────────────────────┘
```

**面板状态**：
- `compact` (420px)：仅列表
- `full` (680px)：列表 + 预览区，选中项时自动展开

**图片加载流程**：
```
选中图片项 → .task 触发
  ├─ 1. CachedFileInfo 异步计算文件元数据
  ├─ 2. ImageDecodeCache.loadImage() 后台解码原图
  │     └─ 解码完成 → 显示原图 (.opacity 淡入动画)
  └─ 3. ImageAnalyzer.analyze() 后台分析
        ├─ QR 码检测
        ├─ OCR 文字提取
        └─ Exif 元数据解析
```

### 复制提示条 (Copy Pill)

**`CopyPillPanel`** — Dynamic Island 风格提示：

- 居中显示在屏幕顶部
- 显示来源应用图标 + 内容摘要
- 带弹簧动画弹出，2 秒后自动淡出
- 仅在主面板未打开时显示

### 快捷操作 (Quick Actions)

**`QuickActionsPanel`** 包含 6 个工具：

| 工具 | 核心实现 |
|------|----------|
| **计算器** | `NSExpression` 表达式求值 |
| **取色器** | `CGDisplay` 截屏 + 鼠标位置像素读取 |
| **二维码** | `CIFilter.qrCodeGenerator()` |
| **便签** | `NSTextView` + 本地文件持久化 |
| **截图** | `CGWindowListCreateImage` + 自定义标注层 |
| **翻译** | 系统翻译 API |

### 设置 (Settings)

**`SettingsManager`** — `ObservableObject` 单例，`UserDefaults` 存储：

- `autoStartMonitoring` — 启动时自动开始监听剪贴板
- `maxHistoryCount` — 最大历史条数
- `launchAtLogin` — 开机自启
- `showMenuBarIcon` — 显示菜单栏图标
- 设置面板通过菜单栏下拉菜单或主面板齿轮按钮呼出

---

## 技术栈

| 类别 | 技术 |
|------|------|
| **语言** | Swift 5.9 |
| **UI 框架** | SwiftUI + AppKit 混合 |
| **最低系统** | macOS 14.0 (Sonoma) |
| **包管理** | Swift Package Manager (纯 SPM，无第三方依赖) |
| **项目生成** | XcodeGen (`project.yml`) |
| **代码规范** | SwiftLint |
| **构建工具** | xcodebuild + Makefile |

### 系统框架

| 框架 | 用途 |
|------|------|
| `AppKit` | 窗口管理、NSPasteboard、NSCollectionView、菜单栏 |
| `SwiftUI` | 所有 UI 视图 |
| `CoreGraphics` | CGEvent Tap 键盘监听、取色器像素读取 |
| `WebKit` | URL 网页预览 |
| `MapKit` | 地址地图展示 |
| `SceneKit` | 3D 模型预览 |
| `PDFKit` | PDF 缩略图 |
| `ImageIO` | 图片解码 |
| `Vision` | OCR 文字识别 |
| `CoreImage` | 二维码检测/生成 |
| `CoreLocation` | 地址地理编码 |

---

## 构建与运行

### 环境要求

- macOS 14.0+
- Xcode 16.0+
- SwiftLint（可选，`brew install swiftlint`）

### 命令

```bash
# 构建 Release 版本
make build

# 构建 Debug 版本
make debug

# 构建并运行
make run

# 安装到 /Applications
make install

# 打包 DMG
make dmg

# 代码检查
make lint

# 代码自动修复
make lint-fix

# 清理构建产物
make clean
```

### 生成 Xcode 项目

项目使用 XcodeGen 管理 `.xcodeproj`，配置在 `project.yml`：

```bash
# 如果已安装 xcodegen
xcodegen generate

# 或直接打开已有的
open MiaoTie.xcodeproj
```

### 首次运行注意事项

1. 应用使用 `LSUIElement = YES`，不显示 Dock 图标，仅在菜单栏运行
2. **双击 Ctrl 唤出面板**需要辅助功能权限：系统设置 → 隐私与安全性 → 辅助功能 → 添加并启用"妙贴"
3. 如未授权，仍可通过菜单栏图标点击打开面板

---

## 编码规范

参见 [CODING_STANDARDS.md](CODING_STANDARDS.md)，核心原则：

- **final class**：所有非继承类标记 `final`
- **访问控制**：不暴露的实现加 `private`
- **weak self**：闭包中始终使用 `[weak self]`
- **MARK 分区**：`// MARK: - SectionName` 组织代码
- **单例模式**：通过 `static let shared` 实现
- **主线程 UI**：`@MainActor` 或显式 `DispatchQueue.main.async`
- **SwiftLint**：构建时自动 lint，遵守 `.swiftlint.yml` 规则
