import AppKit
import SwiftUI
import WebKit

// MARK: - Web Preview View (WKWebView)

/// Loads and displays a web page from a URL string.
/// Navigation is restricted to the initial URL — links and forms are disabled
/// to keep the preview read-only. Users can open the URL in their default browser.
struct WebPreviewView: NSViewRepresentable {
    let urlString: String

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()

        // Disable navigation — preview is read-only
        config.preferences.isElementFullscreenEnabled = false
        config.defaultWebpagePreferences.allowsContentJavaScript = true

        // Inject dark mode CSS as user script
        let darkModeScript = WKUserScript(
            source: """
            (function() {
                var style = document.createElement('style');
                style.textContent = `
                    html {
                        color-scheme: dark;
                    }
                    html, body {
                        background-color: #1e1e1e !important;
                        color: #e0e0e0 !important;
                    }
                    a { color: #6cb6ff !important; }
                    img { opacity: 0.9; }
                    input, textarea, select {
                        background-color: #2d2d2d !important;
                        color: #e0e0e0 !important;
                        border-color: #555 !important;
                    }
                `;
                document.head.appendChild(style);
            })();
            """,
            injectionTime: .atDocumentEnd,
            forMainFrameOnly: true
        )
        config.userContentController.addUserScript(darkModeScript)

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.setValue(false, forKey: "drawsBackground")
        webView.wantsLayer = true
        webView.layer?.cornerRadius = 10
        webView.layer?.masksToBounds = true

        if let url = URL(string: urlString.trimmingCharacters(in: .whitespacesAndNewlines)) {
            let request = URLRequest(url: url)
            webView.load(request)
        }

        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        // Reload only if the URL changes
        guard let url = URL(string: urlString.trimmingCharacters(in: .whitespacesAndNewlines)),
              webView.url?.absoluteString != url.absoluteString else { return }
        webView.load(URLRequest(url: url))
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    // MARK: - Coordinator

    class Coordinator: NSObject, WKNavigationDelegate {
        /// Block all navigation requests after the initial load to keep preview read-only.
        func webView(_ webView: WKWebView,
                     decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            // Allow the initial load
            if navigationAction.navigationType == .other {
                decisionHandler(.allow)
            } else {
                // Block link clicks, form submissions, etc.
                decisionHandler(.cancel)
            }
        }
    }
}

// MARK: - Web Preview Loading State

/// Observable state for async web preview metadata (page title, favicon).
final class WebPreviewState: ObservableObject {
    @Published private(set) var pageTitle: String?
    @Published private(set) var isFetchingMetadata = false
    @Published private(set) var fetchFailed = false

    private var metadataTask: Task<Void, Never>?

    /// Fetch the page title via a HEADless HTML request.
    func fetchMetadata(for urlString: String) {
        metadataTask?.cancel()
        pageTitle = nil
        fetchFailed = false
        isFetchingMetadata = true

        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed) else {
            isFetchingMetadata = false
            fetchFailed = true
            return
        }

        metadataTask = Task { [weak self] in
            guard let self else { return }
            do {
                let (data, response) = try await URLSession.shared.data(from: url)
                guard !Task.isCancelled else { return }

                // Extract <title> from HTML
                if let html = String(data: data, encoding: .utf8),
                   let titleRange = html.range(of: "<title>", options: .caseInsensitive),
                   let endRange = html.range(of: "</title>", options: .caseInsensitive) {
                    let title = html[titleRange.upperBound..<endRange.lowerBound]
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !Task.isCancelled else { return }
                    await MainActor.run { [weak self] in
                        self?.pageTitle = title.isEmpty ? nil : title
                        self?.isFetchingMetadata = false
                    }
                } else {
                    await MainActor.run { [weak self] in
                        self?.isFetchingMetadata = false
                    }
                }
            } catch {
                guard !Task.isCancelled else { return }
                await MainActor.run { [weak self] in
                    self?.isFetchingMetadata = false
                    self?.fetchFailed = true
                }
            }
        }
    }

    func cancel() {
        metadataTask?.cancel()
    }

    deinit {
        metadataTask?.cancel()
    }
}
