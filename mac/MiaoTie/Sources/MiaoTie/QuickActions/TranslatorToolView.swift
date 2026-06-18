import AppKit
import NaturalLanguage
import SwiftUI

// MARK: - Translator Tool View

/// Simple translator that pastes from clipboard, detects language,
/// and launches Dictionary.app or opens a web translation service.
struct TranslatorToolView: View {
    @State private var sourceText = ""
    @State private var translatedText = ""
    @State private var detectedLang = ""
    @State private var targetLang = "zh-Hans"
    @State private var isTranslating = false
    @State private var hasError = false

    private let supportedLanguages: [(code: String, name: String)] = [
        ("zh-Hans", "简体中文"),
        ("zh-Hant", "繁体中文"),
        ("en",      "English"),
        ("ja",      "日本語"),
        ("ko",      "한국어"),
        ("fr",      "Français"),
        ("de",      "Deutsch"),
        ("es",      "Español"),
        ("pt",      "Português"),
        ("it",      "Italiano"),
        ("ru",      "Русский"),
    ]

    var body: some View {
        VStack(spacing: DesignSystem.spacingMD) {
            sourceSection
            controlBar
            targetSection
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 24)
    }

    // MARK: - Source Section

    private var sourceSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                SectionLabel("源文本", icon: "text.bubble")
                Spacer()
                pasteButton
            }
            TextEditor(text: $sourceText)
                .codeEditorStyle(height: 100)
                .onChange(of: sourceText) {
                    if !sourceText.isEmpty {
                        detectLanguage()
                    } else {
                        detectedLang = ""
                    }
                }
            if !detectedLang.isEmpty {
                Text("检测语言: \(detectedLang)")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary.opacity(0.55))
            }
        }
    }

    private var pasteButton: some View {
        Button {
            if let text = NSPasteboard.general.string(forType: .string) {
                sourceText = text
            }
        } label: {
            Label("粘贴", systemImage: "doc.on.clipboard")
                .font(.system(size: 11))
        }
        .buttonStyle(SecondaryButtonStyle())
    }

    // MARK: - Control Bar

    private var controlBar: some View {
        HStack(spacing: 8) {
            Picker("", selection: $targetLang) {
                ForEach(supportedLanguages, id: \.code) { lang in
                    Text(lang.name).tag(lang.code)
                }
            }
            .pickerStyle(.menu)
            .frame(width: 130)
            .labelsHidden()

            Spacer()

            Button {
                performTranslation()
            } label: {
                Label("翻译", systemImage: "arrow.left.arrow.right")
                    .font(.system(size: 11, weight: .semibold))
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(sourceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .keyboardShortcut(.return, modifiers: .command)
        }
    }

    // MARK: - Target Section

    private var targetSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                SectionLabel("翻译结果", icon: "character.bubble")
                Spacer()
                if !translatedText.isEmpty {
                    copyResultButton
                }
            }
            if isTranslating {
                HStack {
                    Spacer()
                    ProgressView()
                        .scaleEffect(0.7)
                    Spacer()
                }
                .frame(height: 100)
            } else if hasError {
                errorView
            } else {
                TextEditor(text: .constant(translatedText))
                    .codeEditorStyle(height: 100)
            }
        }
    }

    private var copyResultButton: some View {
        Button {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(translatedText, forType: .string)
        } label: {
            Label("复制", systemImage: "doc.on.doc")
                .font(.system(size: 11))
        }
        .buttonStyle(SecondaryButtonStyle())
    }

    private var errorView: some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 24))
                .foregroundColor(.yellow.opacity(0.6))
            Text("翻译服务暂不可用")
                .font(.system(size: 12))
                .foregroundColor(.secondary)
            Button("用浏览器翻译") {
                openWebTranslate()
            }
            .buttonStyle(SecondaryButtonStyle())
        }
        .frame(maxWidth: .infinity)
        .frame(height: 100)
        .background(DesignSystem.cardBg)
        .cornerRadius(DesignSystem.radiusMD)
    }

    // MARK: - Logic

    private func detectLanguage() {
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(sourceText)
        if let lang = recognizer.dominantLanguage {
            let locale = Locale.current
            detectedLang = locale.localizedString(forIdentifier: lang.rawValue) ?? lang.rawValue
        }
    }

    private func performTranslation() {
        let cleaned = sourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }

        isTranslating = true
        hasError = false
        translatedText = ""

        Task { @MainActor in
            do {
                let result = try await translateText(cleaned, to: targetLang)
                translatedText = result
                isTranslating = false
            } catch {
                translatedText = ""
                isTranslating = false
                hasError = true
            }
        }
    }

    private func translateText(_ text: String, to target: String) async throws -> String {
        // Use Apple NLLanguage for simple dictionary lookup, or fallback to web
        guard let url = URL(string: "https://translate.googleapis.com/translate_a/single") else {
            throw TranslationError.invalidResponse
        }

        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        components?.queryItems = [
            URLQueryItem(name: "client", value: "gtx"),
            URLQueryItem(name: "sl", value: "auto"),
            URLQueryItem(name: "tl", value: target),
            URLQueryItem(name: "dt", value: "t"),
            URLQueryItem(name: "q", value: text),
        ]

        guard let finalURL = components?.url else { throw TranslationError.invalidResponse }

        let (data, _) = try await URLSession.shared.data(from: finalURL)

        guard let json = try JSONSerialization.jsonObject(with: data) as? [Any],
              let first = json.first as? [Any] else {
            throw TranslationError.invalidResponse
        }

        let parts = first.compactMap { item -> String? in
            guard let arr = item as? [Any], let sentence = arr.first as? String else { return nil }
            return sentence
        }
        return parts.joined()
    }

    private func openWebTranslate() {
        let encoded = sourceText.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let urlStr = "https://translate.google.com/?sl=auto&tl=\(targetLang)&text=\(encoded)"
        if let url = URL(string: urlStr) {
            NSWorkspace.shared.open(url)
        }
    }

    private enum TranslationError: LocalizedError {
        case invalidResponse

        var errorDescription: String? {
            "翻译服务响应异常"
        }
    }
}
