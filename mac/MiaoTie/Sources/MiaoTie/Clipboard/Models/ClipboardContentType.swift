import AppKit
import NaturalLanguage

// MARK: - Clipboard Content Type

/// Semantic type of clipboard content, used for filtering and display.
/// Detection is based on heuristics (URL patterns, file extensions, keyword matching).
enum ClipboardContentType: String, Codable, CaseIterable {
    case text
    case url
    case code
    case json
    case image
    case document      // Word .doc/.docx
    case spreadsheet   // Excel .xls/.xlsx/.csv
    case pdf
    case archive       // .zip .rar .7z .tar.gz
    case folder        // 文件夹
    case swift         // Swift language source code / .swift files
    case ios           // Objective-C / general Apple (.m .mm)
    case android       // .kt .java
    case email
    case number
    case color
    case txt           // .txt 纯文本文件
    case address       // 真实地址
    case model3d       // 3D 模型 .usdz/.obj/.gltf/.glb/.stl
    case markdown      // .md / .markdown
    case video         // 视频 .mp4/.mov/.m4v/.avi 等
    case unknown

    // MARK: - Display Properties

    var sfSymbol: String {
        switch self {
        case .text:        return "text.alignleft"
        case .url:         return "link"
        case .code:        return "chevron.left.forwardslash.chevron.right"
        case .json:        return "curlybraces"
        case .image:       return "photo.fill"
        case .document:    return "doc.richtext.fill"
        case .spreadsheet: return "tablecells.fill"
        case .pdf:         return "doc.text.fill"
        case .archive:     return "archivebox.fill"
        case .folder:      return "folder.fill"
        case .swift:       return "swift"
        case .ios:         return "apple.logo"
        case .android:     return "ant.fill"
        case .email:       return "envelope.fill"
        case .number:      return "number"
        case .color:       return "paintpalette.fill"
        case .address:     return "mappin.and.ellipse"
        case .model3d:     return "cube.transparent"
        case .markdown:    return "doc.richtext"
        case .video:       return "play.rectangle.fill"
        case .txt:         return "doc.text"
        case .unknown:     return "doc.fill"
        }
    }

    /// Brand image for types that need a custom icon beyond SF Symbols.
    var brandImage: NSImage? {
        switch self {
        case .swift:   return Bundle.main.image(forResource: "swift")
        case .android: return Bundle.main.image(forResource: "android")
        default:       return nil
        }
    }

    var label: String {
        switch self {
        case .text:        return "文本"
        case .url:         return "链接"
        case .code:        return "代码"
        case .json:        return "JSON"
        case .image:       return "图片"
        case .document:    return "Word"
        case .spreadsheet: return "Excel"
        case .pdf:         return "PDF"
        case .archive:     return "压缩包"
        case .folder:      return "文件夹"
        case .swift:       return "Swift"
        case .ios:         return "iOS"
        case .android:     return "Android"
        case .email:       return "邮箱"
        case .number:      return "数字"
        case .color:       return "颜色"
        case .address:     return "地址"
        case .model3d:     return "3D模型"
        case .markdown:    return "Markdown"
        case .video:       return "视频"
        case .txt:         return "TXT"
        case .unknown:     return "文件"
        }
    }

    /// Accent tint color for card backgrounds and preview headers.
    var tintColor: NSColor {
        switch self {
        case .text:        return NSColor(white: 0.6, alpha: 1)
        case .url:         return NSColor(calibratedRed: 0.2, green: 0.5, blue: 0.95, alpha: 1)
        case .code:        return NSColor(calibratedRed: 0.6, green: 0.3, blue: 0.9, alpha: 1)
        case .json:        return NSColor(calibratedRed: 0.95, green: 0.55, blue: 0.15, alpha: 1)
        case .image:       return NSColor(calibratedRed: 0.9, green: 0.3, blue: 0.55, alpha: 1)
        case .document:    return NSColor(calibratedRed: 0.15, green: 0.55, blue: 0.85, alpha: 1)
        case .spreadsheet: return NSColor(calibratedRed: 0.2, green: 0.7, blue: 0.35, alpha: 1)
        case .pdf:         return NSColor(calibratedRed: 0.9, green: 0.2, blue: 0.2, alpha: 1)
        case .archive:     return NSColor(calibratedRed: 0.7, green: 0.5, blue: 0.25, alpha: 1)
        case .folder:      return NSColor(calibratedRed: 0.3, green: 0.55, blue: 0.95, alpha: 1)
        case .swift:       return NSColor(calibratedRed: 0.94, green: 0.32, blue: 0.22, alpha: 1) // Swift官方橙 #F05138
        case .ios:         return NSColor.white
        case .android:     return NSColor(calibratedRed: 0.25, green: 0.72, blue: 0.35, alpha: 1)
        case .email:       return NSColor(calibratedRed: 0.35, green: 0.4, blue: 0.85, alpha: 1)
        case .number:      return NSColor(calibratedRed: 0.1, green: 0.65, blue: 0.6, alpha: 1)
        case .color:       return NSColor(calibratedRed: 0.85, green: 0.25, blue: 0.8, alpha: 1)
        case .address:     return NSColor(calibratedRed: 0.2, green: 0.65, blue: 0.95, alpha: 1)
        case .model3d:     return NSColor(calibratedRed: 0.55, green: 0.35, blue: 0.85, alpha: 1)
        case .markdown:    return NSColor(calibratedRed: 0.35, green: 0.55, blue: 0.85, alpha: 1)
        case .video:       return NSColor(calibratedRed: 0.85, green: 0.30, blue: 0.50, alpha: 1)
        case .txt:         return NSColor(white: 0.55, alpha: 1)
        case .unknown:     return NSColor(white: 0.5, alpha: 1)
        }
    }

    // MARK: - Detection

    /// Detect type from clipboard string content using heuristics.
    static func detect(from content: String) -> ClipboardContentType {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .text }

        let lower = trimmed.lowercased()

        // 1. URL
        if lower.hasPrefix("http://") || lower.hasPrefix("https://") || lower.hasPrefix("ftp://") {
            return .url
        }

        // 2. File paths — detect by extension
        if let fileType = detectFileExtension(from: lower) {
            return fileType
        }

        // 2.5 Address — detect real-world address patterns
        if detectAddress(from: trimmed) {
            return .address
        }

        // 3. Email
        if trimmed.contains("@") && trimmed.contains(".") && trimmed.count < 120
            && !trimmed.contains(" ") {
            return .email
        }

        // 4. Color hex
        if trimmed.hasPrefix("#") && trimmed.count <= 9 {
            return .color
        }

        // 5. Number
        if Double(trimmed) != nil && trimmed.count <= 20 {
            return .number
        }

        // 6. JSON
        if trimmed.hasPrefix("{") || trimmed.hasPrefix("[") {
            if let data = trimmed.data(using: .utf8),
               (try? JSONSerialization.jsonObject(with: data)) != nil {
                return .json
            }
        }

        // 6.5 Markdown — heuristic detection (headings, lists, links)
        if detectMarkdown(from: trimmed) {
            return .markdown
        }

        // 7. Code keywords — detect broad code patterns first,
        //    then refine to platform-specific types.
        let codePatterns = [
            "func ", "class ", "import ", "def ", "const ",
            "let ", "var ", "<?php", "#!/", "public class",
            "function ", "return ", "async ", "await ",
            "package ", "struct ", "enum ", "interface ",
            "extends ", "implements ", "namespace ",
        ]
        var isCode = false
        for p in codePatterns {
            if lower.contains(p) { isCode = true; break }
        }
        guard isCode else { return .text }

        // 7.1 Swift-specific patterns (prefer over generic .code)
        if detectSwiftSource(from: trimmed) { return .swift }

        // 7.2 Kotlin-specific patterns
        if detectKotlinSource(from: trimmed) { return .android }

        // 7.3 Java-specific patterns
        if detectJavaSource(from: trimmed) { return .android }

        return .code
    }

    // MARK: - Markdown Detection

    /// Detect Markdown content using heuristic markers (headings, links, lists, code fences).
    private static func detectMarkdown(from text: String) -> Bool {
        let lines = text.components(separatedBy: "\n")
        guard lines.count >= 2 else { return false }

        var score = 0

        for line in lines {
            let trimmedLine = line.trimmingCharacters(in: .whitespaces)
            if trimmedLine.isEmpty { continue }

            // ATX headings: # Heading
            if trimmedLine.hasPrefix("# ") || trimmedLine.hasPrefix("## ") ||
               trimmedLine.hasPrefix("### ") || trimmedLine.hasPrefix("#### ") {
                score += 3
            }
            // Code fences
            if trimmedLine.hasPrefix("```") { score += 2 }
            // Bullet lists: - item or * item
            if trimmedLine.hasPrefix("- ") || trimmedLine.hasPrefix("* ") { score += 1 }
            // Numbered lists: 1. item
            if let first = trimmedLine.first, first.isNumber,
               trimmedLine.contains(". ") {
                let prefix = trimmedLine.prefix(while: { $0.isNumber })
                if prefix.count <= 2 { score += 1 }
            }
            // Markdown links: [text](url)
            if trimmedLine.contains("](") && trimmedLine.contains("[") { score += 2 }
            // Images: ![alt](url)
            if trimmedLine.contains("![") { score += 2 }
            // Bold/italic: **bold** or *italic*
            if trimmedLine.contains("**") || trimmedLine.contains("__") { score += 1 }
            // Blockquote
            if trimmedLine.hasPrefix("> ") { score += 2 }
            // Horizontal rule
            if trimmedLine == "---" || trimmedLine == "***" || trimmedLine == "___" { score += 1 }
        }

        return score >= 4
    }

    // MARK: - Address Detection

    /// Detect if text contains a real-world address using NLP + keyword heuristics.
    static func detectAddress(from text: String) -> Bool {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard t.count >= 2 && t.count <= 500 else { return false }
        if Double(t) != nil { return false }
        if t.hasPrefix("http://") || t.hasPrefix("https://") { return false }

        // Prose / article guard: addresses are concise; if text has multiple
        // sentence-ending punctuation it is almost certainly not an address.
        let sentenceEnders = t.filter { "。！？；…\n".contains($0) }
        if sentenceEnders.count >= 2 { return false }

        // Step 1: NLP place name detection (NLTagger)
        // Only accept NLP result for short text (< 60 chars); longer text
        // that mentions a place name is likely prose, not an address.
        if t.count <= 60 && detectPlaceNameWithNLP(text: t) { return true }

        // Step 2: Keyword heuristics
        if detectAddressWithKeywords(text: t) { return true }

        return false
    }

    // MARK: - NLP Place Name Detection

    /// Use NLTagger to detect place names (landmarks, cities, scenic spots, etc.)
    private static func detectPlaceNameWithNLP(text: String) -> Bool {
        let tagger = NLTagger(tagSchemes: [.nameType])
        tagger.string = text
        let options: NLTagger.Options = [.omitWhitespace, .omitPunctuation, .joinNames]
        var foundPlace = false
        tagger.enumerateTags(in: text.startIndex..<text.endIndex, unit: .word, scheme: .nameType, options: options) { tag, _ in
            if tag == .placeName {
                foundPlace = true
                return false
            }
            return true
        }
        return foundPlace
    }

    // MARK: - Keyword-Based Address Detection

    private static func detectAddressWithKeywords(text: String) -> Bool {
        let t = text

        // Chinese province keywords (exact city/province names)
        let cnProvinceKeywords: Set<String> = [
            "北京", "天津", "上海", "重庆",
            "河北", "山西", "辽宁", "吉林", "黑龙江", "江苏", "浙江", "安徽",
            "福建", "江西", "山东", "河南", "湖北", "湖南", "广东", "海南",
            "四川", "贵州", "云南", "陕西", "甘肃", "青海", "台湾",
            "内蒙古", "广西", "西藏", "宁夏", "新疆", "香港", "澳门",
        ]
        let cnRoadCompounds = ["路", "街", "大道", "大街", "巷", "弄", "胡同", "横街", "正街"]
        let cnHouseCompounds = ["号", "栋", "座", "层", "室", "号楼", "号院", "幢", "单元"]

        // Admin suffix types for regex matching: <Chinese chars> + <admin word>
        let adminSuffixes: [(String, String)] = [
            ("市", "市"), ("区", "区"), ("县", "县"), ("镇", "镇"),
            ("乡", "乡"), ("街道", "街道"), ("村", "村"), ("旗", "旗"),
            ("自治州", "自治州"), ("自治区", "自治区"), ("地区", "地区"), ("盟", "盟"),
        ]

        // Company / organization indicators often found at end of an address
        let cnOrgIndicators: [String] = [
            "公司", "集团", "大厦", "中心", "大楼", "产业园", "科技园",
            "园区", "工厂", "厂", "学院", "大学", "研究院", "医院", "酒店",
            "宾馆", "商场", "广场", "花园", "小区", "公寓", "宿舍",
            "银行", "支行", "分行", "营业部", "办事处", "管理部",
            "管理局", "派出所",
        ]

        // Well-known Chinese landmarks / scenic spots
        let cnLandmarks: Set<String> = [
            // 北京
            "天安门", "故宫", "颐和园", "长城", "八达岭", "鸟巢", "水立方",
            "王府井", "中关村", "天坛", "圆明园", "景山", "北海",
            // 上海
            "外滩", "东方明珠", "城隍庙", "豫园", "南京路", "陆家嘴",
            // 广州
            "白云山", "小蛮腰", "广州塔",
            // 深圳
            "世界之窗", "华强北",
            // 杭州
            "西湖", "灵隐寺", "雷峰塔",
            // 南京
            "中山陵", "夫子庙", "玄武湖",
            // 西安
            "大雁塔", "兵马俑", "华清池", "钟楼",
            // 成都
            "宽窄巷子", "武侯祠", "锦里", "春熙路",
            // 重庆
            "洪崖洞", "解放碑", "朝天门",
            // 武汉
            "黄鹤楼", "户部巷", "光谷",
            // 长沙
            "橘子洲", "岳麓山", "五一广场",
            // 苏州
            "拙政园", "虎丘",
            // 厦门
            "鼓浪屿", "曾厝垵",
            // 丽江/大理
            "丽江古城", "大理古城", "洱海",
            // 其他
            "黄果树", "少林寺", "泰山", "黄山", "九寨沟", "布达拉宫",
        ]

        // --- Detect admin levels via regex to avoid false positives ---
        // Pattern: 1-6 Chinese chars (lazy) followed by an admin suffix word.
        // Lazy quantifier {1,6}? ensures "杭州市滨江区" splits into ["杭州市","滨江区"]
        // rather than one greedy match. \p{Han} covers CJK Unified Ideographs.
        // This matches "杭州市", "滨江区" but NOT "超市", "城市", "地区", "区别".
        let adminPattern: NSRegularExpression? = {
            let parts = adminSuffixes.map {
                "\\p{Han}{1,6}?\(NSRegularExpression.escapedPattern(for: $0.1))"
            }
            let pattern = "(?:" + parts.joined(separator: "|") + ")"
            return try? NSRegularExpression(pattern: pattern, options: [])
        }()
        var matchedAdminTypes = Set<String>()
        var adminMatchedCharCount = 0
        let nsRange = NSRange(t.startIndex..., in: t)
        if let regex = adminPattern {
            regex.enumerateMatches(in: t, options: [], range: nsRange) { match, _, _ in
                guard let match = match else { return }
                let substr = (t as NSString).substring(with: match.range)
                for (key, word) in adminSuffixes where substr.hasSuffix(word) {
                    matchedAdminTypes.insert(key)
                    adminMatchedCharCount += match.range.length
                }
            }
        }
        let adminLevelCount = matchedAdminTypes.count

        // Province is identified by the 省级 keywords OR by having "省" as a matched admin type
        let hasProvinceKeyword = cnProvinceKeywords.contains { t.contains($0) }
        let hasProvinceLevel = matchedAdminTypes.contains("省")
            || matchedAdminTypes.contains("自治区")
            || matchedAdminTypes.contains("自治州")
        let hasProvince = hasProvinceKeyword || hasProvinceLevel

        let hasRoadSuffix = cnRoadCompounds.contains { t.contains($0) }
        let hasRoadDao: Bool = {
            if let regex = try? NSRegularExpression(pattern: "[\u{4e00}-\u{9fff}]{1,4}道", options: []) {
                return regex.firstMatch(in: t, range: nsRange) != nil
            }
            return false
        }()
        let hasHouseSuffix = cnHouseCompounds.contains { t.contains($0) }
        let hasRoad = hasRoadSuffix || hasRoadDao
        let hasLandmark = cnLandmarks.contains { t.contains($0) }
        let hasOrgIndicator = cnOrgIndicators.contains { t.contains($0) }

        // --- Rule: landmark (always strong) ---
        if hasLandmark { return true }

        // --- Rule: 2+ admin levels (no province needed) ---
        // e.g. "杭州市滨江区", "绍兴市柯桥区", "文山县马塘镇"
        if adminLevelCount >= 2 { return true }

        // --- Rule: province + admin/road/house ---
        if hasProvince && adminLevelCount >= 1 { return true }
        if hasProvince && (hasRoad || hasHouseSuffix) { return true }

        // --- Rule: admin + road/house (no province needed) ---
        // e.g. "滨江区江南大道", "柯桥镇人民路6号"
        if adminLevelCount >= 1 && (hasRoad || hasHouseSuffix) { return true }

        // --- Rule: admin + org indicator ---
        // e.g. "杭州市滨江区大华股份有限公司", "余杭区阿里巴巴西溪园区"
        if adminLevelCount >= 1 && hasOrgIndicator { return true }

        // --- Rule: single admin level covering most of the text ---
        // e.g. "浦东新区", "朝阳区", "海淀区" (standalone district/city name)
        // Avoids matching "城市管理综合执法局" where admin-only "城市" is <30% of text.
        if adminLevelCount == 1 && t.count <= 10
            && adminMatchedCharCount >= t.count * 3 / 4 { return true }

        // --- Rule: road + house (traditional address with no admin) ---
        if hasRoad && hasHouseSuffix { return true }

        // --- English address ---
        let enRoadWords = [
            "street", "st", "avenue", "ave", "boulevard", "blvd",
            "road", "rd", "lane", "ln", "drive", "dr", "court", "ct",
            "place", "pl", "way", "circle", "cir", "terrace", "ter", "parkway", "pkwy",
        ]
        let lower = t.lowercased()
        let words = Set(lower.components(separatedBy: .whitespacesAndNewlines))
        let hasEnRoad = enRoadWords.contains { words.contains($0) }
        if hasEnRoad && t.contains(where: { $0.isNumber }) { return true }

        return false
    }

    // MARK: - Swift Source Detection

    /// Detect Swift source code from text content (not file path).
    /// Uses Swift-specific keywords, attributes, and patterns that are unlikely
    /// to appear in other languages.
    private static func detectSwiftSource(from text: String) -> Bool {
        let lower = text.lowercased()

        // Swift-only attributes / macros (very strong signals)
        let swiftAttributes: [String] = [
            "@main", "@state", "@binding", "@stateobject",
            "@observedobject", "@environmentobject", "@environment",
            "@published", "@appstorage", "@sceneStorage", "@focusedValue",
            "@focusedBinding", "@namespace", "@gestureState", "@scaledMetric",
            "@uiapplicationmain", "@nsapplicationmain", "#Preview",
            "@objc", "@iboutlet", "@ibaction", "@ibdesignable", "@ibinspectable",
            "@discardableresult", "@escaping", "@autoclosure",
            "@mainactor", "@sendable", "@globalactor",
        ]
        for attr in swiftAttributes {
            if lower.contains(attr) { return true }
        }

        // Swift-specific type annotations / protocol conformances
        let swiftPatterns: [String] = [
            ": some view", ": view {", ": app {",
            ": observableobject", ": identifiable",
            "codable", "decodable", "encodable",
            "some view", "some viewcontroller",
            "vstack {", "hstack {", "zstack {",
            "navigationStack", "navigationSplitView",
            ".font(", ".foregroundcolor(",
        ]
        for pat in swiftPatterns {
            if lower.contains(pat) { return true }
        }

        // Swift-only framework imports (not file-path imports, just "import Xxx")
        let swiftFrameworks: [String] = [
            "import swiftui", "import appkit", "import uikit",
            "import watchkit", "import combine", "import coredata",
            "import foundation", "import uikit", "import metal",
            "import arkit", "import realitykit", "import scenekit",
            "import spritekit", "import mapkit", "import corelocation",
            "import avfoundation", "import coredata",
            "import natural language", "import vision",
        ]
        for fw in swiftFrameworks {
            if lower.contains(fw) { return true }
        }

        // Swift-only concurrency patterns
        let swiftConcurrency: [String] = [
            "task {", "task {", "await ", "actor ", "nonisolated",
            "mainactor", "globalactor",
            "for try await", "async let",
        ]
        for pat in swiftConcurrency {
            if lower.contains(pat) { return true }
        }

        // Swift optionals / guard-let / if-let
        if lower.contains("guard let") || lower.contains("guard var") { return true }

        // Swift-only optional binding
        if lower.contains("if let ") && lower.contains(" = ") { return true }

        // Swift-only casting operators
        if lower.contains(" as? ") || lower.contains(" as! ") { return true }

        // Swift-only error handling
        if lower.contains("try? ") || lower.contains("try! ") || lower.contains("do {") {
            // "do {" alone is weak; combine with "catch" to avoid false positives
            if lower.contains("catch ") || lower.contains("try ") { return true }
        }

        // Swift nil-coalescing (??) — very rare outside Swift
        if lower.contains(" ?? ") { return true }

        // Swift #-directives (#available, #selector, #keyPath, #colorLiteral, etc.)
        if lower.contains("#available(") || lower.contains("#selector(")
            || lower.contains("#keypath(") || lower.contains("#warning")
            || lower.contains("#error") { return true }

        // Swift type annotation after let/var (e.g. "let x: String")
        let typeAnnotationPatterns = [
            ": string", ": int", ": bool", ": double", ": float",
            ": [string]", ": [int]", ": any",
            ": cgfloat", ": cgpoint", ": cgsize", ": cgrect",
            ": nscolor", ": nsstring", ": nsarray", ": nsdictionary",
            ": uicolor", ": uiview", ": uiviewcontroller",
            ": url", ": data", ": indexpath", ": notification",
            ": timeinterval", ": bundle", ": userdefaults",
        ]
        for pat in typeAnnotationPatterns {
            if lower.contains("let ") && lower.contains(pat) { return true }
        }

        // Swift-only Foundation / UIKit initializers that appear in simple snippets
        let swiftInitPatterns = [
            "url(string:", "bundle.main", "userdefaults.standard",
            "filemanager.default", "notificationcenter.default",
        ]
        for pat in swiftInitPatterns {
            if lower.contains(pat) { return true }
        }

        return false
    }

    // MARK: - Kotlin Source Detection

    /// Detect Kotlin source code from text content.
    private static func detectKotlinSource(from text: String) -> Bool {
        let lower = text.lowercased()

        // Kotlin-only keywords and patterns
        let kotlinPatterns: [String] = [
            "fun ", "val ", // class-level val (not inside a function)
            "import android.",
            "import androidx.",
            "@composable",
            "companion object",
            "sealed class", "sealed interface",
            "data class",
            "suspend fun",
            "by lazy",
            "remember {", "mutableStateOf(",
            "launchedeffect", "sideeffect",
        ]
        for pat in kotlinPatterns {
            if lower.contains(pat) { return true }
        }
        return false
    }

    // MARK: - Java Source Detection

    /// Detect Java source code from text content.
    private static func detectJavaSource(from text: String) -> Bool {
        let lower = text.lowercased()

        let javaPatterns: [String] = [
            "public static void main",
            "system.out.println",
            "system.out.print",
            "import java.",
            "import javax.",
            "@override", // annotation, distinct from Swift's override keyword
            "@suppresswarnings",
            "@nullable", "@nonnull",
        ]
        for pat in javaPatterns {
            if lower.contains(pat) { return true }
        }
        return false
    }

    // MARK: - File Extension Detection

    private static func detectFileExtension(from lower: String) -> ClipboardContentType? {
        // Only treat as file type if the path actually exists on disk
        let expanded = (lower as NSString).expandingTildeInPath
        let isRealFile = (lower.hasPrefix("/") || lower.hasPrefix("~/"))
            && FileManager.default.fileExists(atPath: expanded)
        guard isRealFile else { return nil }

        let imageExts = [".png", ".jpg", ".jpeg", ".gif", ".bmp", ".webp", ".tiff",
                         ".heic", ".heif", ".svg", ".ico", ".raw", ".psd"]
        for ext in imageExts where lower.hasSuffix(ext) { return .image }

        let docExts = [".doc", ".docx", ".rtf", ".odt", ".pages"]
        for ext in docExts where lower.hasSuffix(ext) { return .document }

        let sheetExts = [".xls", ".xlsx", ".csv", ".tsv", ".ods", ".numbers"]
        for ext in sheetExts where lower.hasSuffix(ext) { return .spreadsheet }

        if lower.hasSuffix(".pdf") { return .pdf }

        let videoExts = [".mp4", ".mov", ".m4v", ".avi", ".mkv", ".webm", ".wmv", ".flv", ".3gp", ".ogv"]
        for ext in videoExts where lower.hasSuffix(ext) { return .video }

        let model3dExts = [".usdz", ".usda", ".usdc", ".obj", ".gltf", ".glb", ".stl",
                           ".dae", ".abc", ".fbx"]
        for ext in model3dExts where lower.hasSuffix(ext) { return .model3d }

        let archiveExts = [".zip", ".rar", ".7z", ".tar", ".gz", ".bz2", ".xz",
                           ".tgz", ".tar.gz", ".tar.bz2", ".dmg", ".iso"]
        for ext in archiveExts where lower.hasSuffix(ext) { return .archive }

        // Markdown — detect before general code/txt
        let mdExts = [".md", ".markdown"]
        for ext in mdExts where lower.hasSuffix(ext) { return .markdown }

        // Swift files → .swift (雨燕 icon); Obj-C files → .ios ( icon)
        if lower.hasSuffix(".swift") { return .swift }
        let objcExts = [".m", ".mm"]
        for ext in objcExts where lower.hasSuffix(ext) { return .ios }

        let androidExts = [".kt", ".kts", ".java"]
        for ext in androidExts where lower.hasSuffix(ext) { return .android }

        let codeExts = [
            ".c", ".cpp", ".cc", ".cxx", ".cs", ".h", ".hpp",
            ".py", ".pyw", ".pyx", ".pyi", ".pyc",
            ".js", ".ts",
            ".go", ".rs", ".php", ".rb", ".pl", ".sh", ".bash", ".zsh",
            ".html", ".htm", ".css", ".scss",
            ".sql", ".lua", ".scala",
            ".qml", ".ipynb",
            ".vb", ".vbproj",
            ".fs", ".fsx",
            ".erl", ".ex", ".exs",
            ".r", ".pm",
            ".vue", ".svelte",
        ]
        for ext in codeExts where lower.hasSuffix(ext) { return .code }

        let txtExts = [".txt", ".log",
                       ".yml", ".yaml", ".xml", ".ini", ".cfg", ".conf", ".toml"]
        for ext in txtExts where lower.hasSuffix(ext) { return .txt }

        if lower.contains(".") {
            let ext = (lower as NSString).pathExtension
            if !ext.isEmpty && ext.count <= 10 { return .unknown }
        }

        return nil
    }
}

// MARK: - Bundle Image Helper

private extension Bundle {
    func image(forResource name: String) -> NSImage? {
        guard let path = path(forResource: name, ofType: "png") else { return nil }
        return NSImage(contentsOfFile: path)
    }
}
