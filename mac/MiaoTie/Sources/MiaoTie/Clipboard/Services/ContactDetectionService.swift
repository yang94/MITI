import Foundation
import AppKit

// MARK: - Contact Detection Service

/// 联系人检测服务，基于当前选中的剪贴板项检测联系人信息。
/// 当检测到文本包含"姓名+电话"时，通知 UI 层显示合并提示。
final class ContactDetectionService: ObservableObject {
    static let shared = ContactDetectionService()

    @Published private(set) var detectedContact: ContactInfo?
    @Published private(set) var showContactPrompt = false
    @Published private(set) var contactPreviewText = ""
    @Published private(set) var saveStatus: SaveStatus = .idle

    /// 打开通讯录前隐藏面板的回调（由面板设置）
    var hidePanelHandler: (() -> Void)?

    enum SaveStatus: Equatable {
        case idle
        case saving
        case success(message: String)
        case error(message: String)
    }

    private init() {}

    // MARK: - Item Analysis

    /// 分析选中的剪贴板项，检测是否包含联系人信息
    func analyzeItem(_ item: ClipboardItem) {
        // 只处理文本类型的项
        guard item.type == .text else {
            clearState()
            return
        }

        let trimmed = item.content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            clearState()
            return
        }

        if let contact = ContactDetector.detectContact(from: trimmed) {
            if contact.isComplete {
                detectedContact = contact
                contactPreviewText = buildPreviewText(from: contact)
                showContactPrompt = true
                saveStatus = .idle
                print("[ContactDetection] ✅ 检测到联系人: \(contactPreviewText)")
            } else {
                clearState()
            }
        } else {
            clearState()
        }
    }

    /// 构建联系人预览文本
    private func buildPreviewText(from contact: ContactInfo) -> String {
        var lines: [String] = []
        if let name = contact.name { lines.append("姓名: \(name)") }
        if let phone = contact.phone { lines.append("电话: \(phone)") }
        if let address = contact.address { lines.append("地址: \(address)") }
        if let email = contact.email { lines.append("邮箱: \(email)") }
        return lines.joined(separator: "\n")
    }

    // MARK: - User Actions

    /// 用户确认创建联系人卡片 - 生成 vCard 并用系统通讯录打开
    func confirmCreateContact() {
        guard let contact = detectedContact else { return }

        saveStatus = .saving

        let vcard = buildVCard(from: contact)

        // 写入临时文件并用系统通讯录打开
        let tempDir = FileManager.default.temporaryDirectory
        let fileName = sanitizeFileName(contact.displayTitle) + ".vcf"
        let fileURL = tempDir.appendingPathComponent(fileName)

        do {
            try vcard.write(to: fileURL, atomically: true, encoding: .utf8)
            print("[ContactDetection] 📇 vCard 已生成: \(fileURL.path)")

            // 先隐藏面板，避免浮动窗口遮挡通讯录
            hidePanelHandler?()

            let name = contact.name ?? contact.phone ?? "未知"
            NSWorkspace.shared.open(fileURL)
            saveStatus = .success(message: "已在通讯录中打开「\(name)」")
            print("[ContactDetection] ✅ 已在通讯录中打开: \(name)")

            // 3 秒后清除状态并清理临时文件
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { [weak self] in
                self?.clearState()
                try? FileManager.default.removeItem(at: fileURL)
            }
        } catch {
            DispatchQueue.main.async { [weak self] in
                self?.saveStatus = .error(message: "生成失败: \(error.localizedDescription)")
                print("[ContactDetection] ❌ vCard 写入失败: \(error)")
            }
        }
    }

    /// 根据联系人信息生成 vCard 3.0 格式字符串
    private func buildVCard(from contact: ContactInfo) -> String {
        var lines: [String] = []
        lines.append("BEGIN:VCARD")
        lines.append("VERSION:3.0")

        // 姓名：中文智能拆分为姓和名
        let familyName: String
        let givenName: String
        if let name = contact.name, name.count >= 2 {
            let first = String(name.first!)
            if ContactDetector.chineseSurnames.contains(first) {
                familyName = first
                givenName = String(name.dropFirst())
            } else {
                familyName = ""
                givenName = name
            }
        } else {
            familyName = ""
            givenName = contact.name ?? ""
        }

        let fullName = contact.name ?? contact.phone ?? ""
        lines.append("FN:\(fullName)")
        lines.append("N:\(familyName);\(givenName);;;")

        // 电话
        if let phone = contact.phone, !phone.isEmpty {
            let digits = phone.filter { $0.isNumber || $0 == "+" }
            if !digits.isEmpty {
                lines.append("TEL;TYPE=CELL:\(digits)")
            }
        }

        // 邮箱
        if let email = contact.email, !email.isEmpty {
            lines.append("EMAIL;TYPE=HOME:\(email)")
        }

        // 地址
        if let address = contact.address, !address.isEmpty {
            lines.append("ADR;TYPE=HOME:;;\(address);;;;")
        }

        // 公司
        if let company = contact.company, !company.isEmpty {
            lines.append("ORG:\(company)")
        }

        lines.append("END:VCARD")
        return lines.joined(separator: "\r\n")
    }

    /// 清理文件名中的非法字符
    private func sanitizeFileName(_ name: String) -> String {
        let invalid = CharacterSet(charactersIn: "/\\:*?\"<>|")
        return name.components(separatedBy: invalid).joined(separator: "_")
    }

    /// 用户取消创建联系人卡片
    func cancelCreateContact() {
        clearState()
    }

    /// 忽略当前检测到的联系人
    func ignoreContact() {
        clearState()
    }

    // MARK: - Private Helpers

    private func clearState() {
        detectedContact = nil
        showContactPrompt = false
        contactPreviewText = ""
        saveStatus = .idle
    }
}
