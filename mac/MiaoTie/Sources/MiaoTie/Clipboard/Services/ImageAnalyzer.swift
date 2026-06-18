import AppKit
import CoreImage
import Vision
#if canImport(FoundationModels)
import FoundationModels
#endif

// MARK: - Image Analyzer

/// Analyzes NSImage for QR codes, text (OCR), and image description.
///
/// Description strategy:
/// - macOS 26+: Vision extracts structured data → FoundationModels composes natural language
/// - macOS 14-25: Vision classification + animal recognition → simple Chinese sentence
enum ImageAnalyzer {

    /// Perform full analysis on the given image.
    static func analyze(image: NSImage) async -> ImageAnalysisResult {
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return .empty
        }

        async let qrCodes = detectQRCodes(in: cgImage)
        async let ocrText = recognizeText(in: cgImage)
        async let description = describeImage(cgImage: cgImage)

        let results = await (qrCodes, ocrText, description)
        return ImageAnalysisResult(
            qrCodeTexts: results.0,
            recognizedText: results.1,
            imageDescription: results.2
        )
    }

    // MARK: - QR Code Detection

    private static func detectQRCodes(in cgImage: CGImage) async -> [String] {
        await Task.detached(priority: .userInitiated) {
            let request = VNDetectBarcodesRequest { _, _ in }
            request.symbologies = [.qr]

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do {
                try handler.perform([request])
            } catch {
                print("QR code detection failed: \(error)")
                return []
            }

            return request.results?.compactMap { observation -> String? in
                guard let barcode = observation as? VNBarcodeObservation,
                      let payload = barcode.payloadStringValue else { return nil }
                return payload
            } ?? []
        }.value
    }

    // MARK: - OCR Text Recognition

    private static func recognizeText(in cgImage: CGImage) async -> String? {
        await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest { _, _ in }
            request.recognitionLevel = .accurate
            request.recognitionLanguages = ["zh-Hans", "zh-Hant", "en-US"]
            request.usesLanguageCorrection = true

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do {
                try handler.perform([request])
            } catch {
                print("OCR recognition failed: \(error)")
                return nil
            }

            guard let observations = request.results, !observations.isEmpty else { return nil }

            let lines = observations.compactMap { observation -> String? in
                observation.topCandidates(1).first?.string
            }

            let text = lines.joined(separator: "\n")
            return text.isEmpty ? nil : text
        }.value
    }

    // MARK: - Image Description

    private static func describeImage(cgImage: CGImage) async -> String? {
        // Step 1: Extract structured data with Vision
        guard let visionData = await extractVisionData(cgImage: cgImage) else { return nil }

        // Step 2: Compose description
        // On macOS 26+, use FoundationModels for natural language
        if #available(macOS 26, *) {
            if let result = await composeWithFoundationModels(visionData: visionData) {
                return result
            }
        }

        // Fallback: simple rule-based Chinese sentence
        return composeWithRules(visionData: visionData)
    }

    // MARK: - Vision Data Extraction

    private struct VisionData {
        var classificationLabels: [(name: String, confidence: Float)] = []
        var animalBreed: String?
        var animalBreedConfidence: Float = 0
    }

    private static func extractVisionData(cgImage: CGImage) async -> VisionData? {
        await Task.detached(priority: .userInitiated) {
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            var data = VisionData()

            // General classification
            let classifyRequest = VNClassifyImageRequest { _, _ in }
            do {
                try handler.perform([classifyRequest])
                if let observations = classifyRequest.results as? [VNClassificationObservation] {
                    data.classificationLabels = observations
                        .filter { $0.confidence >= 0.05 }
                        .prefix(10)
                        .map { (name: $0.identifier, confidence: $0.confidence) }
                }
            } catch {
                print("Image classification failed: \(error)")
            }

            // Animal breed recognition
            let animalRequest = VNRecognizeAnimalsRequest { _, _ in }
            do {
                try handler.perform([animalRequest])
                if let observation = animalRequest.results?.first {
                    let specificLabels = observation.labels.filter { label in
                        let id = label.identifier
                        return id != "Animal" && id != "Dog" && id != "Cat"
                            && label.confidence >= 0.3
                    }
                    if let best = specificLabels.max(by: { $0.confidence < $1.confidence }) {
                        data.animalBreed = best.identifier
                        data.animalBreedConfidence = best.confidence
                    }
                }
            } catch {
                // Not all images contain animals
            }

            guard !data.classificationLabels.isEmpty || data.animalBreed != nil else { return nil }
            return data
        }.value
    }

    // MARK: - FoundationModels Composition (macOS 26+)

    @available(macOS 26, *)
    private static func composeWithFoundationModels(visionData: VisionData) async -> String? {
        do {
            let session = LanguageModelSession(
                instructions: "你根据图片分析数据，用一句自然的中文描述图片。像给朋友看照片一样。不加前缀。必须全部使用中文，不要出现任何英文。例如：一只可爱的金毛犬在草地上奔跑。"
            )

            // Build a concise text summary of Vision data
            var info = "图片分类标签："
            for label in visionData.classificationLabels.prefix(5) {
                let translated = translateLabel(label.name)
                info += "\(translated)(\(Int(label.confidence * 100))%), "
            }
            if let breed = visionData.animalBreed {
                let translated = translateLabel(breed)
                info += "识别到动物品种：\(translated)(\(Int(visionData.animalBreedConfidence * 100))%)"
            }

            let response = try await session.respond(
                to: "根据以下图片分析数据，用一句话描述这张图片：\n\(info)",
                generating: String.self
            )
            let description = response.content
            return description.isEmpty ? nil : description
        } catch {
            print("FoundationModels composition failed: \(error)")
            return nil
        }
    }

    // MARK: - Rule-Based Composition (fallback)

    private static func composeWithRules(visionData: VisionData) -> String? {
        let skipIDs: Set<String> = [
            "entity", "physical_entity", "abstraction", "whole", "object",
            "artifact", "instrumentality", "organism", "being", "animal",
            "vertebrate", "chordate", "mammal", "placental", "placental_mammal",
            "eutherian", "eutherian_mammal", "plant", "flora", "substance",
            "material", "matter", "natural_object", "geological_formation",
            "phenomenon", "event", "structure", "construction",
            "surface", "enclosure", "container", "covering", "implement",
            "device", "machine", "conveyance", "dog", "cat",
        ]

        var subject: String?
        var extras: [String] = []

        for label in visionData.classificationLabels {
            let id = label.name.lowercased()
                .replacingOccurrences(of: " ", with: "_")
                .replacingOccurrences(of: "-", with: "_")
            if skipIDs.contains(id) || label.name.contains("/") { continue }

            let translated = translateLabel(label.name)
            // 跳过未识别的标签，避免中英混杂
            if translated == "其他" { continue }
            if subject == nil {
                subject = translated
            } else if extras.count < 2 {
                extras.append(translated)
            }
        }

        if let breed = visionData.animalBreed {
            let translated = translateLabel(breed)
            var sentence = "这是一张\(translated)"
            if !extras.isEmpty {
                sentence += "和\(extras.joined(separator: "、"))"
            }
            sentence += "的照片"
            return sentence
        }

        guard let sub = subject else { return nil }

        var sentence = "这是一张"
        if !extras.isEmpty {
            sentence += "包含\(extras.joined(separator: "和"))的"
        }
        sentence += "\(sub)的照片"
        return sentence
    }

    // MARK: - Label Translation (minimal)

    private static let labelMap: [String: String] = [
        // Vehicles
        "car": "汽车", "sedan": "轿车", "sports_car": "跑车", "suv": "SUV",
        "truck": "卡车", "bus": "公交车", "motorcycle": "摩托车",
        "bicycle": "自行车", "airplane": "飞机", "boat": "船",
        // Animals
        "person": "人物", "face": "人脸",
        "dog": "狗", "cat": "猫", "bird": "鸟", "fish": "鱼",
        "horse": "马", "cow": "牛", "sheep": "羊", "pig": "猪",
        "rabbit": "兔子", "elephant": "大象", "giraffe": "长颈鹿",
        "zebra": "斑马", "panda": "熊猫", "koala": "考拉",
        "bear": "熊", "tiger": "老虎", "lion": "狮子", "monkey": "猴子",
        "snake": "蛇", "frog": "青蛙", "turtle": "乌龟",
        "shark": "鲨鱼", "whale": "鲸鱼", "dolphin": "海豚",
        // Dog breeds
        "golden_retriever": "金毛犬", "labrador_retriever": "拉布拉多",
        "german_shepherd": "德国牧羊犬", "poodle": "贵宾犬",
        "husky": "哈士奇", "siberian_husky": "哈士奇",
        "corgi": "柯基", "bulldog": "斗牛犬", "beagle": "比格犬",
        "pug": "巴哥犬", "chihuahua": "吉娃娃", "dalmatian": "斑点狗",
        "border_collie": "边境牧羊犬", "shiba_inu": "柴犬",
        "samoyed": "萨摩耶", "rottweiler": "罗威纳",
        // Cat breeds
        "persian_cat": "波斯猫", "siamese_cat": "暹罗猫",
        "tabby": "虎斑猫", "egyptian_cat": "埃及猫",
        "ragdoll": "布偶猫", "bengal": "豹猫",
        // Scenes & objects
        "food": "食物", "fruit": "水果", "building": "建筑",
        "sky": "天空", "tree": "树", "flower": "花",
        "water": "水", "mountain": "山", "beach": "海滩",
        "screen": "屏幕", "book": "书", "phone": "手机",
        "keyboard": "键盘", "clock": "时钟", "lamp": "灯",
        "sign": "标牌", "poster": "海报", "painting": "画",
        "document": "文档", "receipt": "收据", "card": "卡片",
    ]

    private static func translateLabel(_ label: String) -> String {
        let key = label.lowercased()
            .replacingOccurrences(of: " ", with: "_")
            .replacingOccurrences(of: "-", with: "_")
        if let hit = labelMap[key] { return hit }
        for (k, v) in labelMap where key.contains(k) { return v }
        // 未收录的标签不在中文输出中使用，避免中英混杂
        return "其他"
    }
}
