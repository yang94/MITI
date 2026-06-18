import AppKit
import SwiftUI
import WebKit

// MARK: - Markdown Preview View

/// Renders Markdown content as formatted HTML using WKWebView.
/// Uses a lightweight JS markdown parser (marked.js) loaded from CDN,
/// with dark-themed GitHub-style CSS for consistent preview appearance.
struct MarkdownPreviewView: NSViewRepresentable {
    let markdown: String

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

        let html = Self.buildHTML(markdown: markdown)
        webView.loadHTMLString(html, baseURL: nil)
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        let html = Self.buildHTML(markdown: markdown)
        webView.loadHTMLString(html, baseURL: nil)
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    // MARK: - HTML Builder

    /// Build a self-contained HTML page with embedded CSS and the Markdown content.
    private static func buildHTML(markdown: String) -> String {
        let escapedMarkdown = markdown
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "`", with: "\\`")
            .replacingOccurrences(of: "$", with: "\\$")
            .replacingOccurrences(of: "\n", with: "\\n")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\r", with: "\\r")
            .replacingOccurrences(of: "\t", with: "\\t")

        return """
        <!DOCTYPE html>
        <html>
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <style>
            :root { color-scheme: dark; }
            body {
                font-family: -apple-system, BlinkMacSystemFont, "SF Pro Text", "Helvetica Neue", sans-serif;
                font-size: 14px;
                line-height: 1.6;
                color: #e0e0e0;
                background-color: #1e1e1e;
                margin: 0;
                padding: 24px 20px 16px;
                word-wrap: break-word;
                overflow-wrap: break-word;
            }
            h1 { font-size: 1.8em; font-weight: 700; margin: 0.6em 0 0.4em; color: #fff; border-bottom: 1px solid #333; padding-bottom: 0.3em; }
            h2 { font-size: 1.4em; font-weight: 600; margin: 0.6em 0 0.3em; color: #f0f0f0; border-bottom: 1px solid #2a2a2a; padding-bottom: 0.25em; }
            h3 { font-size: 1.2em; font-weight: 600; margin: 0.5em 0 0.3em; color: #e8e8e8; }
            h4 { font-size: 1.05em; font-weight: 600; margin: 0.4em 0 0.2em; color: #ddd; }
            h5, h6 { font-size: 1em; font-weight: 600; margin: 0.4em 0 0.2em; color: #ccc; }
            p { margin: 0.5em 0; }
            a { color: #6cb6ff; text-decoration: none; }
            a:hover { text-decoration: underline; }
            strong { color: #f0f0f0; font-weight: 600; }
            em { color: #d0d0d0; }
            code {
                font-family: "SF Mono", "Menlo", "Monaco", monospace;
                font-size: 0.88em;
                background-color: #2d2d2d;
                padding: 0.15em 0.4em;
                border-radius: 4px;
                color: #e8a0e8;
            }
            pre {
                background-color: #282c34;
                border: 1px solid #3a3a3a;
                border-radius: 8px;
                padding: 12px 16px;
                overflow-x: auto;
                margin: 0.6em 0;
            }
            pre code {
                background-color: transparent;
                padding: 0;
                border-radius: 0;
                font-size: 0.85em;
                line-height: 1.5;
                color: #abb2bf;
            }
            blockquote {
                border-left: 3px solid #6cb6ff;
                margin: 0.5em 0;
                padding: 0.3em 1em;
                color: #b0b0b0;
                background-color: rgba(108, 182, 255, 0.05);
                border-radius: 0 4px 4px 0;
            }
            ul, ol { padding-left: 1.8em; margin: 0.4em 0; }
            li { margin: 0.2em 0; }
            li::marker { color: #888; }
            hr { border: none; border-top: 1px solid #333; margin: 1em 0; }
            table { border-collapse: collapse; width: 100%; margin: 0.6em 0; }
            th { background-color: #2d2d2d; font-weight: 600; text-align: left; }
            th, td { border: 1px solid #3a3a3a; padding: 6px 12px; }
            tr:nth-child(even) { background-color: rgba(255,255,255,0.02); }
            img { max-width: 100%; border-radius: 6px; }
            input[type="checkbox"] { margin-right: 6px; accent-color: #6cb6ff; }
        </style>
        </head>
        <body>
        <div id="content"></div>
        <script src="https://cdn.jsdelivr.net/npm/marked/marked.min.js"></script>
        <script>
            var md = "\(escapedMarkdown)";
            document.getElementById('content').innerHTML = marked.parse(md);
        </script>
        <noscript>
            <pre style="white-space: pre-wrap; word-wrap: break-word;">\(markdown)</pre>
        </noscript>
        </body>
        </html>
        """
    }

    // MARK: - Coordinator

    class Coordinator: NSObject, WKNavigationDelegate {
        /// Block all navigation — preview is read-only.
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

// MARK: - Markdown Parsing State

/// Async parser for clipboard Markdown content (in-memory).
/// Used when the clipboard contains raw Markdown text (not a file path).
final class MarkdownParseState: ObservableObject {
    @Published private(set) var renderedHTML: String?
    @Published private(set) var isParsing = false
    @Published private(set) var parseFailed = false

    private var parseTask: Task<Void, Never>?

    /// Parse Markdown content to attributed string for quick inline display.
    func parseMarkdown(_ markdown: String) {
        parseTask?.cancel()
        renderedHTML = nil
        parseFailed = false
        isParsing = true

        parseTask = Task { [weak self] in
            guard let self else { return }
            // The MarkdownPreviewView handles rendering directly,
            // this state is for metadata extraction (e.g., heading outline)
            guard !Task.isCancelled else { return }
            await MainActor.run { [weak self] in
                self?.renderedHTML = markdown
                self?.isParsing = false
            }
        }
    }

    func cancel() {
        parseTask?.cancel()
    }

    deinit {
        parseTask?.cancel()
    }
}
