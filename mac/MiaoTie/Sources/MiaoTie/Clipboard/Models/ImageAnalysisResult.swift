import Foundation

// MARK: - Image Analysis Result

/// Result of image analysis containing QR codes, recognized text, and classification.
struct ImageAnalysisResult: Equatable {
    let qrCodeTexts: [String]
    let recognizedText: String?
    let imageDescription: String?

    var hasAnyResult: Bool {
        !qrCodeTexts.isEmpty || recognizedText != nil || imageDescription != nil
    }

    static let empty = ImageAnalysisResult(
        qrCodeTexts: [],
        recognizedText: nil,
        imageDescription: nil
    )
}
