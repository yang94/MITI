# 妙贴 (MiaoTie) — Windows 版

> Windows 系统托盘剪贴板管理器 — 基于 Qt 6 + C++20，双击 Ctrl 呼出，玻璃质感面板。

---

## 功能特性

### 核心功能
| 功能 | 描述 |
|------|------|
| **剪贴板历史** | 自动记录剪贴板内容，支持文本、图片、文件等多种类型 |
| **双击 Ctrl 唤醒** | 通过 `SetWindowsHookEx(WH_KEYBOARD_LL)` 全局键盘 Hook |
| **Dynamic Island 提示** | 复制新内容时，屏幕顶部弹出灵动岛风格的复制提示条 |
| **智能分类过滤** | 全部 / 文本 / 图片 / 文件 / 链接 / 彩色 / 联系人 七种分类 |
| **全文搜索** | 实时搜索剪贴板历史，高亮匹配内容 |
| **来源追溯** | 显示每条内容的来源应用 |

### 预览功能
| 类型 | 预览方式 |
|------|----------|
| **图片** | 原图显示 + 尺寸信息 |
| **代码** | 关键词语法高亮（支持 Swift/Python/JS/C++/Go 等） |
| **Markdown** | 渲染为富文本预览 |
| **URL** | 网页标题 + 描述元数据抓取 |
| **地址** | 地址文本展示 |

### 快捷操作工具
| 工具 | 功能 |
|------|------|
| **计算器** | 表达式计算 |
| **取色器** | 屏幕任意位置取色，自动复制色值 |
| **二维码** | 输入文本生成二维码图片 |
| **便签** | 临时记事贴，自动保存 |
| **翻译** | 中英双向翻译 (Google Translate API) |

---

## 项目结构

```
MiaoTie.Windows/
├── CMakeLists.txt              # CMake 构建配置 (Qt 6)
├── resources/                  # 应用资源
└── src/
    ├── main.cpp                # 应用入口，单实例检测
    ├── app/
    │   ├── Application.h/cpp   # 应用生命周期 & 全局协调
    ├── models/
    │   ├── ClipboardItem.h/cpp        # 剪贴板数据模型
    │   ├── ClipboardContentType.h/cpp # 内容类型检测
    │   ├── ContactInfo.h/cpp         # 联系人解析
    │   └── FilterGroup.h             # 分类过滤定义
    ├── services/
    │   ├── ClipboardManager.h/cpp     # 剪贴板轮询 + 持久化 (单例)
    │   ├── SearchService.h/cpp        # 全文搜索 + 高亮
    │   └── GlobalHotkey.h/cpp         # 全局键盘 Hook
    ├── ui/
    │   ├── ClipboardPanel.h/cpp       # 主面板 (搜索+列表+预览)
    │   ├── CopyPillWidget.h/cpp       # 复制提示浮动条
    │   ├── QuickActionsPanel.h/cpp    # 快捷操作面板
    │   ├── SettingsPanel.h/cpp        # 设置面板
    │   ├── cards/
    │   │   ├── ClipboardCard.h/cpp    # 列表项卡片
    │   │   └── ClipboardListView.h/cpp # 高性能滚动列表
    │   ├── preview/
    │   │   ├── ImagePreview.h/cpp     # 图片预览
    │   │   ├── CodePreview.h/cpp      # 代码语法高亮预览
    │   │   ├── MarkdownPreview.h/cpp  # Markdown 富文本预览
    │   │   ├── WebPreview.h/cpp       # URL 网页预览
    │   │   └── AddressMapPreview.h/cpp # 地址预览
    │   └── tools/
    │       ├── CalculatorTool.h/cpp    # 计算器
    │       ├── ColorPickerTool.h/cpp   # 取色器
    │       ├── QRTool.h/cpp            # 二维码生成
    │       ├── NotesTool.h/cpp         # 便签
    │       └── TranslatorTool.h/cpp    # 翻译
    ├── settings/
    │   └── SettingsManager.h/cpp       # 用户设置 (QSettings)
    └── design/
        └── DesignTokens.h/cpp          # 设计令牌 (颜色/字体/间距)
```

---

## 技术栈

| 类别 | 技术 |
|------|------|
| **语言** | C++20 |
| **UI 框架** | Qt 6.5+ (Widgets) |
| **构建系统** | CMake 3.22+ |
| **目标系统** | Windows 10+ / Windows 11 |
| **编译器** | MSVC 2022 或 MinGW-w64 |

### Windows 原生 API
| API | 用途 |
|------|------|
| `SetWindowsHookEx(WH_KEYBOARD_LL)` | 全局键盘监听（双击 Ctrl） |
| `DwmSetWindowAttribute` | Acrylic/Mica 毛玻璃效果 |
| `keybd_event` | 模拟粘贴 |
| `GetForegroundWindow` + `QueryFullProcessImageNameW` | 来源应用检测 |
| `QSettings` (Registry) | 设置持久化 |

---

## 构建与运行

### 环境要求

- **Windows 10 (20H1+)** 或 Windows 11
- **Visual Studio 2022** (MSVC 17.x) — 社区版免费
- **CMake 3.22+** — VS 2022 自带
- **Qt 6.5+** — 脚本会自动安装，无需手动下载
- **Python 3** — Windows 可选，用于 `pip install aqtinstall`

### 🚀 最简单方式：双击 build.bat

直接把整个 `MiaoTie.Windows` 文件夹拷到 Windows 上，然后：

```
双击: scripts/build.bat
```

**脚本会自动做三件事：**
1. 📦 自动下载安装 Qt 6.8.0（约 2GB，只需一次）
2. 🔨 编译生成 `MiaoTie.exe`
3. 📁 输出到 `out\MiaoTie\` 文件夹

如果没有检测到 Qt，会自动调用 `install_qt.ps1` 帮你装好，全程无需手动操作。

> 首次运行需要下载 Qt（约 2GB），请保持网络畅通，等待 10-20 分钟。

### 🔧 手动控制

```powershell
# 仅安装 Qt（不编译）
.\scripts\install_qt.ps1

# 仅编译（需要先装好 Qt）
.\scripts\build.ps1

# 编译 + 打包 NSIS 安装程序
.\scripts\build.ps1 -Installer

# 编译 Debug 版本
.\scripts\build.ps1 -Debug
```

### 手动构建（高级）

```powershell
mkdir build && cd build
cmake .. -G "Visual Studio 17 2022" -A x64 -DCMAKE_PREFIX_PATH="C:/Qt/6.8.0/msvc2022_64"
cmake --build . --config Release --parallel

# 部署 Qt 依赖
C:\Qt\6.8.0\msvc2022_64\bin\windeployqt.exe Release\MiaoTie.exe
```

### 📁 产物

构建完成后在 `out\MiaoTie\` 目录：
```
out\MiaoTie\
├── MiaoTie.exe            # 主程序
├── run.bat                # 快速启动
├── Qt6Core.dll            # Qt 运行时
├── Qt6Gui.dll
├── ...                    # 其他依赖
└── resources\             # 应用资源
```

绿色免安装，直接把 `out\MiaoTie\` 文件夹拷到任意电脑即可运行。

### 安装包

如果想生成安装程序，需要安装 [NSIS](https://nsis.sourceforge.io/Download)：
```powershell
winget install NSIS.NSIS
.\scripts\build.ps1 -Installer   # 在 out\ 生成 MiaoTie_Setup.exe
```

应用启动后会在系统托盘显示图标：
- **右键托盘图标** → 菜单（剪贴板 / 快捷操作 / 设置 / 退出）
- **双击 Ctrl** → 呼出剪贴板主面板
- **Ctrl+Shift+Space** → 呼出快捷操作面板

---

## 与 macOS 版本的对应关系

| macOS (Swift + AppKit/SwiftUI) | Windows (C++ + Qt 6) |
|------|------|
| `AppDelegate.swift` | `Application.h/cpp` |
| `ClipboardManager.swift` | `ClipboardManager.h/cpp` |
| `ClipboardPanel.swift` | `ClipboardPanel.h/cpp` |
| `CGEvent.tapCreate` (keyboard tap) | `SetWindowsHookEx(WH_KEYBOARD_LL)` |
| `NSPasteboard.general` | `QApplication::clipboard()` |
| `UserDefaults` | `QSettings` (Windows Registry) |
| `CopyPillPanel.swift` | `CopyPillWidget.h/cpp` |
| `NSVisualEffectView` (glass) | `DwmSetWindowAttribute` (Acrylic/Mica) |
| `NSCollectionView` | `QScrollArea` + custom widgets |

---

## 编码规范

- **C++20**: 使用 `constexpr`、`std::chrono`
- **命名空间**: 浅层命名或 `DesignTokens` 作为组织用途
- **#pragma once**: 头文件保护
- **signal/slot**: Qt 信号槽连接 UI 与业务
- **RAII**: 资源通过 unique_ptr / 自动管理
