import AppKit
import PDFKit
import CoreLocation

// MARK: - Preview Content Loader

/// Async loader for file preview content (PDF thumbnails, text files, geocoding).
/// Manages cancellation of in-flight loads when the user selects a different item.
@MainActor
final class PreviewContentLoader: ObservableObject {
    @Published var pdfPageThumbnails: [NSImage] = []
    @Published var fileContent: String?
    @Published var isTooLarge = false
    @Published var isLoading = false
    @Published var loadFailed = false
    @Published var geocodedPlacemark: CLPlacemark?
    @Published var isGeocoding = false
    @Published var geocodeFailed = false

    private var currentItemId: UUID?
    private var loadTask: Task<Void, Never>?

    private nonisolated static let textSizeLimit: Int64 = 5 * 1024 * 1024

    nonisolated static let textReadableExts: Set<String> = [
        "txt", "md", "markdown", "log", "csv", "tsv",
        "yml", "yaml", "xml", "json", "ini", "cfg", "conf", "toml",
        "swift", "m", "mm", "kt", "kts", "java", "py", "js", "ts",
        "c", "cpp", "cc", "cxx", "cs", "h", "hpp",
        "go", "rs", "php", "rb", "pl", "sh", "bash", "zsh",
        "html", "htm", "css", "scss", "sql", "lua", "scala",
        "r", "pm", "vue", "svelte", "erl", "ex", "exs",
        "qml", "ipynb", "vb", "fs", "fsx", "vbproj",
    ]

    // MARK: - Load

    func load(for item: ClipboardItem, resolvedPath: String? = nil, ext: String? = nil) {
        guard item.id != currentItemId else { return }
        loadTask?.cancel()
        currentItemId = item.id

        // Reset
        pdfPageThumbnails = []
        fileContent = nil
        isTooLarge = false
        loadFailed = false
        geocodedPlacemark = nil
        isGeocoding = false
        geocodeFailed = false

        // Use pre-resolved path if available, otherwise fall back to sync resolve
        let path: String
        let fileExt: String
        if let p = resolvedPath, let e = ext {
            path = p
            fileExt = e
        } else {
            let trimmed = item.content.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let expanded = Self.resolvePath(trimmed) else {
                isLoading = false
                return
            }
            path = expanded
            fileExt = URL(fileURLWithPath: expanded).pathExtension.lowercased()
        }

        isLoading = true

        loadTask = Task { [weak self] in
            if fileExt == "pdf" {
                await self?.loadPDF(path: path)
            } else if Self.textReadableExts.contains(fileExt) {
                await self?.loadTextFile(path: path)
            } else {
                await MainActor.run { self?.isLoading = false }
            }
        }
    }

    func cancel() {
        loadTask?.cancel()
        loadTask = nil
        geocodeTask?.cancel()
        geocodeTask = nil
        // Reset all published state to avoid stale data across tab switches
        pdfPageThumbnails = []
        fileContent = nil
        isTooLarge = false
        isLoading = false
        loadFailed = false
        geocodedPlacemark = nil
        isGeocoding = false
        geocodeFailed = false
        currentItemId = nil
    }

    // MARK: - Geocoding

    private var geocodeTask: Task<Void, Never>?

    func geocode(address: String) {
        geocodeTask?.cancel()
        geocodedPlacemark = nil
        geocodeFailed = false
        isGeocoding = true

        geocodeTask = Task { [weak self] in
            let geocoder = CLGeocoder()
            do {
                let placemarks = try await geocoder.geocodeAddressString(address)
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    self?.geocodedPlacemark = placemarks.first
                    self?.isGeocoding = false
                    self?.geocodeFailed = placemarks.isEmpty
                }
            } catch {
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    self?.geocodedPlacemark = nil
                    self?.isGeocoding = false
                    self?.geocodeFailed = true
                }
            }
        }
    }

    // MARK: - Private Loading

    private func loadPDF(path: String) async {
        let doc = await Task.detached(priority: .userInitiated) {
            PDFDocument(url: URL(fileURLWithPath: path))
        }.value

        guard let doc = doc else {
            await MainActor.run { [weak self] in
                self?.isLoading = false
                self?.loadFailed = true
            }
            return
        }

        let pageCount = doc.pageCount
        let pages = (0..<pageCount).compactMap { doc.page(at: $0) }

        // Generate thumbnails on background thread
        let thumbs = await Task.detached(priority: .userInitiated) {
            pages.map { page -> NSImage in
                let rect = page.bounds(for: .mediaBox)
                let aspect = rect.width > 0 ? rect.height / rect.width : 1.4
                let w: CGFloat = 300
                let h = w * aspect
                return page.thumbnail(of: CGSize(width: w, height: h), for: .mediaBox)
            }
        }.value

        await MainActor.run { [weak self] in
            self?.pdfPageThumbnails = thumbs
            self?.isLoading = false
        }
    }

    private func loadTextFile(path: String) async {
        let result: (content: String?, tooLarge: Bool) = await Task.detached(priority: .userInitiated) {
            guard let attrs = try? FileManager.default.attributesOfItem(atPath: path),
                  let size = attrs[.size] as? Int64 else {
                return (nil, false)
            }
            guard size <= Self.textSizeLimit else {
                return (nil, true)
            }
            // Try UTF-8
            if let s = try? String(contentsOfFile: path, encoding: .utf8) {
                return (s, false)
            }
            return (nil, false)
        }.value

        await MainActor.run { [weak self] in
            self?.fileContent = result.content
            self?.isTooLarge = result.tooLarge
            self?.loadFailed = (result.content == nil && !result.tooLarge)
            self?.isLoading = false
        }
    }

    private static func resolvePath(_ content: String) -> String? {
        let expanded = content.hasPrefix("~/")
            ? (content as NSString).expandingTildeInPath
            : content
        guard FileManager.default.fileExists(atPath: expanded) else { return nil }
        return expanded
    }
}
