import Foundation

// MARK: - Contact Info

/// 联系人信息模型，用于存储从剪贴板检测到的联系人数据。
/// 支持检测姓名、电话、地址等字段，并可合并为联系人卡片。
struct ContactInfo: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String?
    var phone: String?
    var address: String?
    var email: String?
    var company: String?
    var notes: String?
    let timestamp: Date
    var sourceItems: [UUID] // 原始剪贴板项的ID
    
    init(id: UUID = UUID(),
         name: String? = nil,
         phone: String? = nil,
         address: String? = nil,
         email: String? = nil,
         company: String? = nil,
         notes: String? = nil,
         timestamp: Date = Date(),
         sourceItems: [UUID] = []) {
        self.id = id
        self.name = name
        self.phone = phone
        self.address = address
        self.email = email
        self.company = company
        self.notes = notes
        self.timestamp = timestamp
        self.sourceItems = sourceItems
    }
    
    /// 检查联系人信息是否完整（至少包含姓名和电话）
    var isComplete: Bool {
        return name != nil && phone != nil
    }
    
    /// 显示标题（优先使用姓名，否则使用电话）
    var displayTitle: String {
        if let name = name, !name.isEmpty {
            return name
        } else if let phone = phone, !phone.isEmpty {
            return phone
        } else {
            return "未知联系人"
        }
    }
    
    /// 显示副标题（组合关键信息）
    var displaySubtitle: String {
        var parts: [String] = []
        if let phone = phone, !phone.isEmpty {
            parts.append(phone)
        }
        if let address = address, !address.isEmpty {
            parts.append(address)
        }
        if let email = email, !email.isEmpty {
            parts.append(email)
        }
        return parts.joined(separator: " · ")
    }
    
    static func == (lhs: ContactInfo, rhs: ContactInfo) -> Bool {
        lhs.id == rhs.id
    }
}

// MARK: - Clipboard Sequence

/// 剪贴板操作序列，用于跟踪连续的复制操作
struct ClipboardSequence: Identifiable {
    let id: UUID
    var items: [ClipboardItem]
    let startTime: Date
    var lastUpdateTime: Date
    
    init(items: [ClipboardItem] = [], startTime: Date = Date()) {
        self.id = UUID()
        self.items = items
        self.startTime = startTime
        self.lastUpdateTime = startTime
    }
    
    /// 检查序列是否仍在活动状态（最近30秒内更新）
    var isActive: Bool {
        return Date().timeIntervalSince(lastUpdateTime) < 30
    }
    
    /// 检查序列是否包含可能的联系人信息
    var mayContainContact: Bool {
        guard items.count >= 2 else { return false }
        
        // 检查是否包含不同类型的文本（姓名、电话、地址）
        let textItems = items.filter { $0.type == .text }
        if textItems.count < 2 { return false }
        
        // 检查时间间隔是否紧凑（每项间隔不超过5秒）
        for i in 1..<textItems.count {
            let timeDiff = textItems[i].timestamp.timeIntervalSince(textItems[i-1].timestamp)
            if timeDiff > 5 {
                return false
            }
        }
        
        return true
    }
    
}

// MARK: - Contact Detection

/// 从文本中提取联系人信息
struct ContactDetector {
    
    /// 从文本中检测并提取所有可能的联系人字段
    static func detectContactFields(from text: String) -> ContactFields {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        
        return ContactFields(
            name: detectName(from: trimmed),
            phone: detectPhoneNumber(from: trimmed),
            address: detectAddress(from: trimmed),
            email: detectEmail(from: trimmed),
            company: detectCompany(from: trimmed)
        )
    }
    
    /// 检测姓名（支持从混合文本中提取）
    static func detectName(from text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        
        // 将文本按空格/逗号/换行等分隔符拆分，逐段检测
        let separators = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "，,、；;。."))
        let segments = trimmed.components(separatedBy: separators).filter { !$0.isEmpty }
        
        for segment in segments {
            // 中文姓名：2-4个字符，主要为中文字符
            if let chineseName = detectChineseName(from: segment) {
                return chineseName
            }
        }
        
        // 如果分段未找到，尝试整体检测（处理纯姓名文本）
        if let chineseName = detectChineseName(from: trimmed) {
            return chineseName
        }
        
        // 英文姓名：2-3个单词，首字母大写
        if let englishName = detectEnglishName(from: trimmed) {
            return englishName
        }
        
        return nil
    }
    
    /// 常见中文姓氏（百家姓前 100 位）
    static let chineseSurnames: Set<String> = [
        "王", "李", "张", "刘", "陈", "杨", "黄", "赵", "周", "吴",
        "徐", "孙", "马", "胡", "朱", "郭", "何", "罗", "高", "林",
        "郑", "梁", "谢", "唐", "许", "韩", "冯", "邓", "曹", "彭",
        "曾", "肖", "田", "董", "潘", "袁", "蔡", "蒋", "余", "于",
        "杜", "叶", "程", "苏", "魏", "吕", "丁", "任", "沈", "姚",
        "卢", "姜", "崔", "钟", "谭", "陆", "汪", "范", "金", "石",
        "廖", "贾", "夏", "韦", "付", "方", "白", "邹", "孟", "熊",
        "秦", "邱", "江", "尹", "薛", "闫", "段", "雷", "侯", "龙",
        "史", "陶", "黎", "贺", "顾", "毛", "郝", "龚", "邵", "万",
        "钱", "严", "覃", "武", "戴", "莫", "孔", "向", "汤", "欧",
    ]

    /// 常见非人名的中文短语（避免误识别为姓名）
    private static let chineseNonNamePatterns: Set<String> = [
        "现在", "当前", "之前", "之后", "以上", "以下", "全部",
        "马上", "立即", "完成", "取消", "确定", "返回", "继续",
        "开始", "结束", "删除", "编辑", "添加", "修改", "保存",
        "复制", "粘贴", "前往", "正在", "已经", "没有", "可以",
        "所以", "因为", "但是", "如果", "还有", "并且", "或者",
    ]

    /// 检测中文姓名
    private static func detectChineseName(from text: String) -> String? {
        guard text.count >= 2 && text.count <= 4 else { return nil }

        // 检查是否主要为中文字符
        let chineseCharacters = text.filter { character in
            let scalar = character.unicodeScalars.first!
            return (0x4E00...0x9FFF).contains(scalar.value)
        }

        guard Double(chineseCharacters.count) / Double(text.count) > 0.7 else { return nil }

        // 排除包含数字、英文、常见标点
        let invalidChars = CharacterSet(charactersIn: "0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ@#%&*()_+-=[]{}|;:,.<>?/~")
        guard text.rangeOfCharacter(from: invalidChars) == nil else { return nil }

        // 首个字符必须是常见姓氏
        guard let first = text.first, chineseSurnames.contains(String(first)) else { return nil }

        // 排除常见非人名短词
        guard !chineseNonNamePatterns.contains(text) else { return nil }

        return text
    }
    
    /// 检测英文姓名
    private static func detectEnglishName(from text: String) -> String? {
        let words = text.components(separatedBy: .whitespaces)
        guard words.count >= 2 && words.count <= 3 else { return nil }
        
        // 检查每个单词是否以大写字母开头
        for word in words {
            guard let firstChar = word.first, firstChar.isUppercase else {
                return nil
            }
        }
        
        // 排除包含数字或特殊字符
        let invalidChars = CharacterSet(charactersIn: "0123456789@#%&*()_+-=[]{}|;:,.<>?/~")
        guard text.rangeOfCharacter(from: invalidChars) == nil else { return nil }
        
        return text
    }
    
    /// 检测电话号码
    static func detectPhoneNumber(from text: String) -> String? {
        let cleaned = text.filter { $0.isNumber || $0 == "+" || $0 == "-" || $0 == "(" || $0 == ")" || $0 == " " || $0 == "." }
        
        // 中国手机号：11位数字，以13/14/15/16/17/18/19开头
        let chineseMobilePattern = #"1[3-9]\d{9}"#
        if let range = cleaned.range(of: chineseMobilePattern, options: .regularExpression) {
            let phone = String(cleaned[range])
            if phone.count == 11 {
                return formatPhoneNumber(phone)
            }
        }
        
        // 固定电话：区号+号码
        let landlinePattern = #"0\d{2,3}-?\d{7,8}"#
        if let range = cleaned.range(of: landlinePattern, options: .regularExpression) {
            return formatPhoneNumber(String(cleaned[range]))
        }
        
        // 国际号码：+开头或包含国家代码
        let internationalPattern = #"\+\d{1,3}[\s\-]?\d+"#
        if let range = cleaned.range(of: internationalPattern, options: .regularExpression) {
            return formatPhoneNumber(String(cleaned[range]))
        }
        
        // 通用数字格式：7-15位数字
        let digits = cleaned.filter { $0.isNumber }
        if digits.count >= 7 && digits.count <= 15 {
            return formatPhoneNumber(digits)
        }
        
        return nil
    }
    
    /// 格式化电话号码
    private static func formatPhoneNumber(_ phone: String) -> String {
        let digits = phone.filter { $0.isNumber }
        
        // 中国手机号格式化：xxx-xxxx-xxxx
        if digits.count == 11 && digits.hasPrefix("1") {
            let index3 = digits.index(digits.startIndex, offsetBy: 3)
            let index7 = digits.index(digits.startIndex, offsetBy: 7)
            return "\(digits[..<index3])-\(digits[index3..<index7])-\(digits[index7...])"
        }
        
        // 固定电话格式化：xxx-xxxxxxx
        if digits.count == 8 && digits.hasPrefix("0") {
            let index4 = digits.index(digits.startIndex, offsetBy: 4)
            return "\(digits[..<index4])-\(digits[index4...])"
        }
        
        return digits
    }
    
    /// 检测地址
    static func detectAddress(from text: String) -> String? {
        // 使用ClipboardContentType的地址检测逻辑
        if ClipboardContentType.detectAddress(from: text) {
            return text.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return nil
    }
    
    /// 检测邮箱
    static func detectEmail(from text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard trimmed.contains("@") && trimmed.contains(".") else { return nil }
        guard trimmed.count < 120 else { return nil }
        guard !trimmed.contains(" ") else { return nil }
        
        // 更严格的邮箱格式检查
        let emailPattern = #"^[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$"#
        if let _ = trimmed.range(of: emailPattern, options: .regularExpression) {
            return trimmed
        }
        
        return nil
    }
    
    /// 检测公司/组织名称
    static func detectCompany(from text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        
        // 公司名称通常包含"公司"、"科技"、"有限"、"集团"等关键词
        let companyKeywords = ["公司", "科技", "有限", "集团", "股份", "企业", "工作室", "中心", "研究院", "实验室", "Inc", "Ltd", "Co.", "Corp"]
        
        for keyword in companyKeywords {
            if trimmed.contains(keyword) && trimmed.count > 2 && trimmed.count < 50 {
                return trimmed
            }
        }
        
        return nil
    }
    
    /// 从单段文本中检测联系人信息（便捷方法）
    static func detectContact(from text: String) -> ContactInfo? {
        let fields = detectContactFields(from: text.trimmingCharacters(in: .whitespacesAndNewlines))
        guard fields.name != nil || fields.phone != nil else { return nil }
        return ContactInfo(
            name: fields.name,
            phone: fields.phone,
            address: fields.address,
            email: fields.email,
            company: fields.company
        )
    }

    /// 从多个文本片段中合并联系人信息
    static func mergeContactFields(from texts: [String]) -> ContactInfo? {
        var mergedFields = ContactFields()
        
        for text in texts {
            let fields = detectContactFields(from: text)
            mergedFields = mergedFields.merging(fields)
        }
        
        // 至少需要姓名或电话才能构成有效联系人
        guard mergedFields.name != nil || mergedFields.phone != nil else {
            return nil
        }
        
        return ContactInfo(
            name: mergedFields.name,
            phone: mergedFields.phone,
            address: mergedFields.address,
            email: mergedFields.email,
            company: mergedFields.company
        )
    }
}

/// 联系人字段容器
struct ContactFields {
    var name: String?
    var phone: String?
    var address: String?
    var email: String?
    var company: String?
    
    init(name: String? = nil, phone: String? = nil, address: String? = nil, email: String? = nil, company: String? = nil) {
        self.name = name
        self.phone = phone
        self.address = address
        self.email = email
        self.company = company
    }
    
    /// 合并两个字段集合
    func merging(_ other: ContactFields) -> ContactFields {
        return ContactFields(
            name: self.name ?? other.name,
            phone: self.phone ?? other.phone,
            address: self.address ?? other.address,
            email: self.email ?? other.email,
            company: self.company ?? other.company
        )
    }
}

// MARK: - Clipboard Sequence Extension

extension ClipboardSequence {
    /// 从序列中提取联系人信息（使用增强检测器）。
    /// 支持单条文本（如 "张三 13800138000"）或多条连续复制的文本片段。
    func extractContactInfo() -> ContactInfo? {
        let textItems = items.filter { $0.type == .text }
        guard !textItems.isEmpty else { return nil }

        let texts = textItems.map { $0.content.trimmingCharacters(in: .whitespacesAndNewlines) }
        
        // 尝试从所有文本中提取联系人字段
        var mergedFields = ContactFields()
        for text in texts {
            let fields = ContactDetector.detectContactFields(from: text)
            mergedFields = mergedFields.merging(fields)
        }
        
        // 检查是否有足够的信息构成联系人
        guard mergedFields.name != nil || mergedFields.phone != nil else {
            return nil
        }
        
        // 创建联系人并设置 sourceItems
        var contact = ContactInfo(
            name: mergedFields.name,
            phone: mergedFields.phone,
            address: mergedFields.address,
            email: mergedFields.email,
            company: mergedFields.company
        )
        contact.sourceItems = textItems.map { $0.id }
        return contact
    }
}
