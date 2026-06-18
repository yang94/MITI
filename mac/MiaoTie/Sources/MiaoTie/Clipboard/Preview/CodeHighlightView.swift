import AppKit
import SwiftUI
import WebKit

// MARK: - Code Highlight View

/// Renders source code with syntax highlighting and line numbers using WKWebView + highlight.js.
/// JS and CSS are bundled locally so there is zero network delay.
struct CodeHighlightView: NSViewRepresentable {
    let code: String
    let language: String
    let fontPointSize: CGFloat

    init(code: String, language: String = "", fontPointSize: CGFloat = 12) {
        self.code = code
        self.language = language
        self.fontPointSize = fontPointSize
    }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.preferences.isElementFullscreenEnabled = false
        config.defaultWebpagePreferences.allowsContentJavaScript = true

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.setValue(false, forKey: "drawsBackground")
        webView.wantsLayer = true
        webView.layer?.cornerRadius = 10
        webView.layer?.masksToBounds = true
        webView.enclosingScrollView?.verticalScrollElasticity = .allowed
        webView.enclosingScrollView?.horizontalScrollElasticity = .none

        let html = Self.buildHTML(code: code, language: language, fontSize: fontPointSize)
        webView.loadHTMLString(html, baseURL: nil)
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        let html = Self.buildHTML(code: code, language: language, fontSize: fontPointSize)
        webView.loadHTMLString(html, baseURL: nil)
        webView.enclosingScrollView?.verticalScrollElasticity = .allowed
        webView.enclosingScrollView?.horizontalScrollElasticity = .none
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    // MARK: - Language Mapping

    /// Maps file extensions to highlight.js language identifiers.
    static func languageForExtension(_ ext: String) -> String {
        let map: [String: String] = [
            "swift": "swift",
            "m":     "objectivec",
            "mm":    "objectivec",
            "kt":    "kotlin",
            "kts":   "kotlin",
            "java":  "java",
            "py":    "python",
            "js":    "javascript",
            "jsx":   "javascript",
            "ts":    "typescript",
            "tsx":   "typescript",
            "c":     "c",
            "cpp":   "cpp",
            "cc":    "cpp",
            "cxx":   "cpp",
            "cs":    "csharp",
            "h":     "c",
            "hpp":   "cpp",
            "go":    "go",
            "rs":    "rust",
            "php":   "php",
            "rb":    "ruby",
            "pl":    "perl",
            "sh":    "bash",
            "bash":  "bash",
            "zsh":   "bash",
            "html":  "xml",
            "htm":   "xml",
            "css":   "css",
            "scss":  "scss",
            "sql":   "sql",
            "lua":   "lua",
            "scala": "scala",
            "r":     "r",
            "vue":   "xml",
            "svelte":"xml",
            "erl":   "erlang",
            "ex":    "elixir",
            "exs":   "elixir",
            "json":  "json",
            "xml":   "xml",
            "yaml":  "yaml",
            "yml":   "yaml",
            "toml":  "ini",
            "ini":   "ini",
            "cfg":   "ini",
            "conf":  "ini",
            "md":    "markdown",
            "markdown": "markdown",
            "dockerfile": "dockerfile",
            "makefile":   "makefile",
        ]
        return map[ext.lowercased()] ?? ""
    }

    /// Maps ClipboardContentType to highlight.js language identifier.
    static func languageForType(_ type: ClipboardContentType) -> String {
        switch type {
        case .swift: return "swift"
        case .ios:   return "objectivec"
        case .android: return "java"
        case .code:  return ""
        default:     return ""
        }
    }

    // MARK: - Bundled Resources (loaded once)

    private static let bundledCSS: String = {
        if let url = Bundle.main.url(forResource: "atom-one-dark.min", withExtension: "css"),
           let css = try? String(contentsOf: url, encoding: .utf8) {
            return css
        }
        return ""
    }()

    private static let bundledJS: String = {
        if let url = Bundle.main.url(forResource: "highlight.min", withExtension: "js"),
           let js = try? String(contentsOf: url, encoding: .utf8) {
            return js
        }
        return ""
    }()

    // MARK: - HTML Builder

    private static func buildHTML(code: String, language: String, fontSize: CGFloat) -> String {
        // HTML-escape code for safe embedding
        let htmlCode = code
            .replacingOccurrences(of: "&",  with: "&amp;")
            .replacingOccurrences(of: "<",  with: "&lt;")
            .replacingOccurrences(of: ">",  with: "&gt;")
            .replacingOccurrences(of: "</script>", with: "<\\/script>")
            .replacingOccurrences(of: "</style>",  with: "<\\/style>")

        // Pre-build gutter HTML in Swift (avoids JS DOM overhead for large files)
        let lineCount = code.components(separatedBy: "\n").count
        var gutterHTML = ""
        for i in 1...lineCount {
            gutterHTML += "<span>\(i)</span>"
        }

        let langClass = language.isEmpty ? "" : " class=\"language-\(language)\""

        return """
        <!DOCTYPE html>
        <html>
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <style>\(bundledCSS)</style>
        <style>
            :root { color-scheme: dark; }
            * { margin: 0; padding: 0; box-sizing: border-box; }

            body {
                font-family: "SF Mono", "Menlo", "Monaco", "Courier New", monospace;
                font-size: \(fontSize)px;
                line-height: 1.55;
                color: #abb2bf;
                background-color: #282c34;
            }

            .code-wrapper {
                display: flex;
                min-height: 100vh;
            }

            .gutter {
                flex-shrink: 0;
                padding: 14px 10px 14px 14px;
                text-align: right;
                user-select: none;
                -webkit-user-select: none;
                color: #5c6370;
                background-color: #282c34;
                border-right: 1px solid #3b4048;
                font-size: \(fontSize - 1)px;
                line-height: 1.55;
            }
            .gutter span {
                display: block;
                min-width: 2em;
            }

            .code-area {
                flex: 1;
                padding: 14px 16px 14px 14px;
                overflow-x: auto;
            }
            .code-area pre {
                margin: 0; padding: 0;
                background: transparent;
                font-family: inherit;
                font-size: inherit;
                line-height: inherit;
            }
            .code-area code {
                font-family: inherit;
                font-size: inherit;
                line-height: inherit;
                background: transparent;
                padding: 0;
            }

            .fallback {
                white-space: pre-wrap;
                word-break: break-word;
                padding: 14px 16px;
                color: #abb2bf;
                font-family: inherit;
                font-size: inherit;
                line-height: inherit;
            }
        </style>
        </head>
        <body>
        <div class="code-wrapper">
            <div class="gutter">\(gutterHTML)</div>
            <div class="code-area">
                <pre><code\(langClass) id="code-block">\(htmlCode)</code></pre>
            </div>
        </div>
        <script>\(bundledJS)</script>
        <script>
            hljs.highlightElement(document.getElementById('code-block'));
        </script>
        <noscript>
            <pre class="fallback">\(htmlCode)</pre>
        </noscript>
        </body>
        </html>
        """
    }

    // MARK: - Coordinator

    class Coordinator: NSObject, WKNavigationDelegate {
        func webView(_ webView: WKWebView,
                     decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            if navigationAction.navigationType == .other {
                decisionHandler(.allow)
            } else {
                decisionHandler(.cancel)
            }
        }
    }
}
