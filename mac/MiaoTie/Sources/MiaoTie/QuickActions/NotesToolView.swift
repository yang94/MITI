import AppKit
import SwiftUI

// MARK: - Notes Tool View

/// A lightweight quick-notes scratchpad with auto-save to UserDefaults.
struct NotesToolView: View {
    @State private var text: String = ""
    @State private var lastSaved: Date = .distantPast
    @State private var isSaving = false
    @State private var wordCount = 0
    @State private var charCount = 0
    @State private var saveWorkItem: DispatchWorkItem?

    private let storageKey = "miaoTie_quickNotes"

    var body: some View {
        VStack(spacing: DesignSystem.spacingMD) {
            toolbar
            editorArea
            statusBar
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 24)
        .onAppear {
            loadNotes()
        }
        .onChange(of: text) {
            updateCounts()
            scheduleAutoSave()
        }
    }

    // MARK: - Toolbar

    private var toolbar: some View {
        HStack(spacing: 8) {
            Button {
                text = ""
                saveNotes()
            } label: {
                Label("清空", systemImage: "trash")
                    .font(.system(size: 11))
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(text.isEmpty)

            Spacer()

            Button {
                if let clipboard = NSPasteboard.general.string(forType: .string) {
                    text += clipboard
                }
            } label: {
                Label("粘贴", systemImage: "doc.on.clipboard")
                    .font(.system(size: 11))
            }
            .buttonStyle(SecondaryButtonStyle())

            Button {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(text, forType: .string)
            } label: {
                Label("复制全部", systemImage: "doc.on.doc")
                    .font(.system(size: 11))
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(text.isEmpty)
        }
    }

    // MARK: - Editor

    private var editorArea: some View {
        TextEditor(text: $text)
            .font(.system(size: DesignSystem.fontBody))
            .scrollContentBackground(.hidden)
            .padding(10)
            .background(DesignSystem.inputBg)
            .cornerRadius(DesignSystem.radiusMD)
            .overlay(
                RoundedRectangle(cornerRadius: DesignSystem.radiusMD)
                    .stroke(DesignSystem.border, lineWidth: 0.5)
            )
            .frame(maxHeight: .infinity)
    }

    // MARK: - Status Bar

    private var statusBar: some View {
        HStack(spacing: 12) {
            Text("字数: \(wordCount)")
                .font(.system(size: 10))
                .foregroundColor(.secondary.opacity(0.45))

            Text("字符: \(charCount)")
                .font(.system(size: 10))
                .foregroundColor(.secondary.opacity(0.45))

            Spacer()

            if isSaving {
                HStack(spacing: 4) {
                    ProgressView()
                        .scaleEffect(0.6)
                    Text("保存中...")
                        .font(.system(size: 10))
                }
                .foregroundColor(.secondary.opacity(0.45))
            } else if lastSaved != .distantPast {
                Text("已保存 \(timeAgo(from: lastSaved))")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary.opacity(0.45))
            }
        }
        .padding(.horizontal, 4)
    }

    // MARK: - Persistence

    private func loadNotes() {
        text = UserDefaults.standard.string(forKey: storageKey) ?? ""
        updateCounts()
    }

    private func saveNotes() {
        isSaving = true
        UserDefaults.standard.set(text, forKey: storageKey)
        lastSaved = Date()

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            isSaving = false
        }
    }

    private func scheduleAutoSave() {
        saveWorkItem?.cancel()
        let workItem = DispatchWorkItem {
            saveNotes()
        }
        saveWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0, execute: workItem)
    }

    // MARK: - Helpers

    private func updateCounts() {
        charCount = text.count
        let words = text.components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
        wordCount = words.count
    }

    private func timeAgo(from date: Date) -> String {
        let interval = Int(Date().timeIntervalSince(date))
        if interval < 60 { return "刚刚" }
        if interval < 3600 { return "\(interval / 60) 分钟前" }
        return "\(interval / 3600) 小时前"
    }
}
