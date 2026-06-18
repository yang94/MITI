import AppKit
import SwiftUI

// MARK: - Screenshot Editor Panel

/// Self-retaining annotation editor for screenshot images.
///
/// Uses a separate delegate object (not `self`) to avoid the fragile pattern
/// of NSWindow acting as its own delegate.  The SwiftUI view references the
/// panel via a weak wrapper to break the retain cycle.
final class ScreenshotEditorPanel: NSWindow {

    private let screenshotImage: NSImage
    private var onDismiss: (() -> Void)?
    private var selfRetain: ScreenshotEditorPanel?
    private let closeGuard = ScreenshotEditorDelegate()
    private var contentReady = false

    init(image: NSImage, onDismiss: @escaping () -> Void) {
        dispatchPrecondition(condition: .onQueue(.main))
        self.screenshotImage = image

        // Calculate initial window size to fit image with max constraints
        let maxW: CGFloat = NSScreen.main?.visibleFrame.width ?? 1200
        let maxH: CGFloat = NSScreen.main?.visibleFrame.height ?? 900
        let scaled = fitSize(image.size, in: CGSize(width: maxW - 100, height: maxH - 100))
        let winW = max(scaled.width, 500)
        let winH = max(scaled.height, 400)

        let contentRect = NSRect(origin: .zero, size: NSSize(width: winW + 60, height: winH + 100))

        super.init(
            contentRect: contentRect,
            styleMask: [.titled, .resizable, .closable, .miniaturizable],
            backing: .buffered,
            defer: true
        )

        self.onDismiss = onDismiss
        self.selfRetain = self
        self.delegate = closeGuard

        title = "截图编辑器"
        isReleasedWhenClosed = false
        minSize = NSSize(width: 480, height: 340)

        closeGuard.onWillClose = { [weak self] in
            guard let self = self else { return }
            self.selfRetain = nil
            self.onDismiss?()
            self.onDismiss = nil
        }
    }

    // MARK: - Public

    func show() {
        if !contentReady {
            setupContent()
        }
        NSApp.activate(ignoringOtherApps: true)
        center()
        makeKeyAndOrderFront(nil)
    }

    private func setupContent() {
        contentReady = true
        let weakRef = WeakEditorRef(panel: self)
        let rootView = ScreenshotEditorView(
            image: screenshotImage,
            dismissAction: { [weak self] in self?.dismissEditor() }
        )
            .ignoresSafeArea()
            .environmentObject(weakRef)

        let hosting = NSHostingView(rootView: rootView)
        hosting.autoresizingMask = [.width, .height]
        contentView = hosting
    }

    func dismissEditor() {
        // Idempotent — window may already be closing via close button
        guard delegate != nil else { return }
        delegate = nil                 // detach delegate so close doesn't re-enter
        orderOut(nil)
        close()
    }
}

// MARK: - Weak Reference (breaks SwiftUI → NSWindow retain cycle)

final class WeakEditorRef: ObservableObject {
    @MainActor weak var panel: ScreenshotEditorPanel?
    init(panel: ScreenshotEditorPanel) { self.panel = panel }
}

// MARK: - Separate Delegate (avoids self-as-delegate fragility)

private final class ScreenshotEditorDelegate: NSObject, NSWindowDelegate {
    var onWillClose: (() -> Void)?

    func windowWillClose(_ notification: Notification) {
        onWillClose?()
        onWillClose = nil
    }
}

// MARK: - Fit Size Helper

private func fitSize(_ size: NSSize, in max: CGSize) -> NSSize {
    guard size.width > 0, size.height > 0 else { return NSSize(width: 500, height: 400) }
    let ratio = size.width / size.height
    let maxRatio = max.width / max.height

    if ratio > maxRatio {
        return NSSize(width: min(size.width, max.width),
                      height: min(size.width, max.width) / ratio)
    } else {
        return NSSize(width: min(size.height, max.height) * ratio,
                      height: min(size.height, max.height))
    }
}

// MARK: - Screenshot Editor View (SwiftUI)

struct ScreenshotEditorView: View {
    let image: NSImage
    var dismissAction: () -> Void = {}

    @EnvironmentObject private var weakRef: WeakEditorRef

    @State private var annotations: [ScreenshotAnnotation] = []
    @State private var selectedTool: AnnotationTool = .arrow
    @State private var selectedColor: ScreenshotAnnotColor = .red
    @State private var lineWidth: AnnotLineWidth = .medium

    // In-progress drawing
    @State private var isDrawing = false
    @State private var drawStart: CGPoint = .zero
    @State private var drawCurrent: CGPoint = .zero

    // Text input (inline overlay, avoids .sheet NSWindow lifecycle issues)
    @State private var showTextInput = false
    @State private var textInputPoint: CGPoint = .zero
    @State private var textInputContent: String = ""
    @FocusState private var textInputFocused: Bool

    // Displayed image size from layout
    @State private var displayImageSize: CGSize = .zero

    var body: some View {
        VStack(spacing: 0) {
            toolbarView

            // Canvas area
            GeometryReader { geometry in
                let canvasSize = geometry.size
                ZStack {
                    // Background image + size tracking via preference
                    Image(nsImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .overlay(
                            GeometryReader { imgGeo in
                                Color.clear
                                    .preference(key: ImageSizeKey.self,
                                                value: imgGeo.size)
                            }
                        )

                    // Annotations canvas
                    AnnotationCanvasView(
                        annotations: annotations,
                        imageSize: displayImageSize,
                        isDrawing: isDrawing,
                        drawStart: drawStart,
                        drawCurrent: drawCurrent,
                        selectedTool: selectedTool,
                        selectedColor: selectedColor,
                        lineWidth: lineWidth
                    )

                    // Inline text input overlay
                    if showTextInput {
                        textInputOverlay(canvasSize: canvasSize)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 1)
                        .onChanged { value in
                            handleDragChanged(value, canvasSize: canvasSize)
                        }
                        .onEnded { value in
                            handleDragEnded(value, canvasSize: canvasSize)
                        }
                )
                .onTapGesture { location in
                    guard !showTextInput else { return }
                    if selectedTool == .text {
                        textInputPoint = location
                        textInputContent = ""
                        showTextInput = true
                        textInputFocused = true
                    }
                }
            }
            .background(Color(NSColor.controlBackgroundColor))

            bottomBar
        }
        .onPreferenceChange(ImageSizeKey.self) { size in
            displayImageSize = size
        }
    }

    // MARK: - Text Input Overlay (replaces .sheet)

    private func textInputOverlay(canvasSize: CGSize) -> some View {
        ZStack {
            Color.black.opacity(0.25)
                .onTapGesture { dismissTextInput() }
            VStack(spacing: 12) {
                Text("输入标注文字")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.primary)
                TextField("输入文字...", text: $textInputContent)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 220)
                    .focused($textInputFocused)
                    .onSubmit { commitTextInput() }
                HStack(spacing: 12) {
                    Button("取消") { dismissTextInput() }
                        .keyboardShortcut(.escape, modifiers: [])
                    Button("确定") { commitTextInput() }
                        .keyboardShortcut(.return, modifiers: [])
                }
            }
            .padding(20)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(NSColor.windowBackgroundColor))
                    .shadow(radius: 8)
            )
        }
    }

    private func commitTextInput() {
        if !textInputContent.isEmpty {
            let ann = ScreenshotAnnotation(
                tool: .text,
                startPoint: textInputPoint,
                endPoint: textInputPoint,
                color: selectedColor,
                lineWidth: lineWidth.rawValue,
                text: textInputContent
            )
            annotations.append(ann)
        }
        showTextInput = false
        textInputContent = ""
    }

    private func dismissTextInput() {
        showTextInput = false
        textInputContent = ""
    }

    // MARK: - Toolbar

    private var toolbarView: some View {
        HStack(spacing: 0) {
            HStack(spacing: 2) {
                ForEach(AnnotationTool.allCases) { tool in
                    toolButton(tool)
                }
            }
            .padding(.leading, 12)

            Divider().frame(height: 20).padding(.horizontal, 10)

            HStack(spacing: 4) {
                ForEach(ScreenshotAnnotColor.allCases) { color in
                    colorButton(color)
                }
            }

            Divider().frame(height: 20).padding(.horizontal, 10)

            HStack(spacing: 4) {
                ForEach(AnnotLineWidth.allCases, id: \.rawValue) { width in
                    lineWidthButton(width)
                }
            }

            Spacer()

            HStack(spacing: 6) {
                Button {
                    if !annotations.isEmpty { annotations.removeLast() }
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                        .font(.system(size: 13))
                }
                .buttonStyle(.plain)
                .disabled(annotations.isEmpty)
                .help("撤销 (⌘Z)")
                .keyboardShortcut("z", modifiers: .command)

                Button {
                    annotations.removeAll()
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 13))
                }
                .buttonStyle(.plain)
                .disabled(annotations.isEmpty)
                .help("清除全部标注")
            }
            .padding(.trailing, 12)
        }
        .frame(height: 38)
        .background(Color(NSColor.windowBackgroundColor).opacity(0.97))
    }

    private func toolButton(_ tool: AnnotationTool) -> some View {
        let isSelected = selectedTool == tool
        return Button {
            selectedTool = tool
        } label: {
            Image(systemName: tool.icon)
                .font(.system(size: 14))
                .frame(width: 30, height: 28)
                .background(
                    RoundedRectangle(cornerRadius: 5)
                        .fill(isSelected ? Color.accentColor.opacity(0.15) : Color.clear)
                )
                .foregroundColor(isSelected ? .accentColor : .secondary)
        }
        .buttonStyle(.plain)
        .help(tool.rawValue)
    }

    private func colorButton(_ color: ScreenshotAnnotColor) -> some View {
        let isSelected = selectedColor == color
        return Button {
            selectedColor = color
        } label: {
            Circle()
                .fill(color.color)
                .frame(width: 16, height: 16)
                .overlay(
                    Circle()
                        .stroke(isSelected ? Color.white : Color.clear, lineWidth: 2)
                        .frame(width: isSelected ? 18 : 16, height: isSelected ? 18 : 16)
                )
                .overlay(
                    Circle()
                        .stroke(Color.primary.opacity(0.2), lineWidth: 0.5)
                )
                .shadow(color: color.color.opacity(isSelected ? 0.4 : 0), radius: 3)
        }
        .buttonStyle(.plain)
        .help(color.rawValue)
    }

    private func lineWidthButton(_ width: AnnotLineWidth) -> some View {
        let isSelected = lineWidth == width
        return Button {
            lineWidth = width
        } label: {
            VStack(spacing: 2) {
                RoundedRectangle(cornerRadius: 1)
                    .fill(isSelected ? Color.accentColor : Color.secondary.opacity(0.5))
                    .frame(width: 20, height: width.rawValue)
            }
            .frame(width: 28, height: 24)
            .background(
                RoundedRectangle(cornerRadius: 4)
                    .fill(isSelected ? Color.accentColor.opacity(0.12) : Color.clear)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Bottom Bar

    private var bottomBar: some View {
        HStack(spacing: 12) {
            Text("标注数量: \(annotations.count)")
                .font(.system(size: 10))
                .foregroundColor(.secondary)

            Spacer()

            Button {
                renderAndCopy()
            } label: {
                Label("拷贝到剪贴板", systemImage: "doc.on.clipboard")
                    .font(.system(size: 11, weight: .medium))
            }
            .buttonStyle(SecondaryButtonStyle())

            Button {
                renderAndSave()
            } label: {
                Label("保存文件", systemImage: "square.and.arrow.down")
                    .font(.system(size: 11, weight: .medium))
            }
            .buttonStyle(PrimaryButtonStyle())

            Button("取消") {
                dismissAction()
            }
            .font(.system(size: 11))
            .buttonStyle(SecondaryButtonStyle())
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color(NSColor.windowBackgroundColor).opacity(0.97))
    }

    // MARK: - Drag Handling

    private func handleDragChanged(_ value: DragGesture.Value, canvasSize: CGSize) {
        guard !showTextInput else { return }
        if !isDrawing {
            isDrawing = true
            drawStart = value.startLocation
        }
        drawCurrent = value.location
    }

    private func handleDragEnded(_ value: DragGesture.Value, canvasSize: CGSize) {
        guard isDrawing else { return }
        isDrawing = false

        let start = value.startLocation
        let end = value.location

        let convStart = toImageCoords(start, canvasSize: canvasSize)
        let convEnd = toImageCoords(end, canvasSize: canvasSize)

        if selectedTool != .pen {
            let dx = abs(convEnd.x - convStart.x)
            let dy = abs(convEnd.y - convStart.y)
            guard dx > 4 || dy > 4 else { return }
        }

        let annotation = ScreenshotAnnotation(
            tool: selectedTool,
            startPoint: convStart,
            endPoint: convEnd,
            color: selectedColor,
            lineWidth: lineWidth.rawValue,
            text: nil
        )
        annotations.append(annotation)
    }

    private func toImageCoords(_ point: CGPoint, canvasSize: CGSize) -> CGPoint {
        guard image.size.width > 0, image.size.height > 0 else { return point }
        let imgRatio = image.size.width / image.size.height
        let canvasRatio = canvasSize.width / canvasSize.height

        var displayW: CGFloat
        var displayH: CGFloat
        var offsetX: CGFloat = 0
        var offsetY: CGFloat = 0

        if canvasRatio > imgRatio {
            displayH = canvasSize.height
            displayW = displayH * imgRatio
            offsetX = (canvasSize.width - displayW) / 2
        } else {
            displayW = canvasSize.width
            displayH = displayW / imgRatio
            offsetY = (canvasSize.height - displayH) / 2
        }

        guard displayW > 0, displayH > 0 else { return point }
        let x = (point.x - offsetX) / displayW * image.size.width
        let y = (point.y - offsetY) / displayH * image.size.height
        return CGPoint(x: max(0, min(x, image.size.width)),
                       y: max(0, min(y, image.size.height)))
    }

    // MARK: - Render & Export

    /// Render composite to image, then copy/save via the panel's methods.
    private func renderComposite() -> NSImage? {
        let size = image.size
        guard size.width > 0, size.height > 0 else { return nil }
        let composite = NSImage(size: size)
        composite.lockFocus()
        image.draw(in: NSRect(origin: .zero, size: size))
        let ctx = NSGraphicsContext.current?.cgContext
        for annotation in annotations {
            drawAnnotation(annotation, in: ctx)
        }
        composite.unlockFocus()
        return composite
    }

    private func renderAndCopy() {
        guard let img = renderComposite() else { return }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.writeObjects([img])
    }

    private func renderAndSave() {
        guard let img = renderComposite() else { return }
        let sp = NSSavePanel()
        sp.allowedContentTypes = [.png]
        sp.nameFieldStringValue = "Screenshot_\(DateFormatter.screenshot.string(from: Date())).png"
        sp.begin { response in
            guard response == .OK, let url = sp.url,
                  let tiff = img.tiffRepresentation,
                  let bmp = NSBitmapImageRep(data: tiff),
                  let png = bmp.representation(using: .png, properties: [:]) else { return }
            try? png.write(to: url)
        }
    }

    private func drawAnnotation(_ ann: ScreenshotAnnotation, in ctx: CGContext?) {
        guard let ctx = ctx else { return }

        let color = ann.color.nsColor
        ctx.setStrokeColor(color.cgColor)
        ctx.setFillColor(color.withAlphaComponent(0.15).cgColor)
        ctx.setLineWidth(ann.lineWidth)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        switch ann.tool {
        case .arrow:
            drawArrow(from: ann.startPoint, to: ann.endPoint, in: ctx)
        case .rect:
            ctx.stroke(ann.rect)
        case .circle:
            let c = ann.center
            ctx.strokeEllipse(in: CGRect(
                x: c.x - ann.radius, y: c.y - ann.radius,
                width: ann.radius * 2, height: ann.radius * 2
            ))
        case .text:
            if let text = ann.text {
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: NSFont.systemFont(ofSize: max(12, ann.lineWidth * 4)),
                    .foregroundColor: ann.color.nsColor,
                ]
                (text as NSString).draw(at: ann.startPoint, withAttributes: attrs)
            }
        case .highlight:
            ctx.setFillColor(ann.color.nsColor.withAlphaComponent(0.3).cgColor)
            ctx.fill(ann.rect)
        case .pen:
            ctx.setStrokeColor(color.cgColor)
            ctx.setLineWidth(ann.lineWidth)
            ctx.move(to: ann.startPoint)
            ctx.addLine(to: ann.endPoint)
            ctx.strokePath()
        }
    }

    private func drawArrow(from start: CGPoint, to end: CGPoint, in ctx: CGContext) {
        ctx.move(to: start)
        ctx.addLine(to: end)
        ctx.strokePath()

        let dx = end.x - start.x
        let dy = end.y - start.y
        let length = sqrt(dx * dx + dy * dy)
        guard length > 0 else { return }

        let ux = dx / length
        let uy = dy / length
        let arrowLength: CGFloat = min(14, length / 3)
        let arrowAngle: CGFloat = .pi / 6

        let p1 = CGPoint(
            x: end.x - arrowLength * (ux * cos(arrowAngle) - uy * sin(arrowAngle)),
            y: end.y - arrowLength * (uy * cos(arrowAngle) + ux * sin(arrowAngle))
        )
        let p2 = CGPoint(
            x: end.x - arrowLength * (ux * cos(-arrowAngle) - uy * sin(-arrowAngle)),
            y: end.y - arrowLength * (uy * cos(-arrowAngle) + ux * sin(-arrowAngle))
        )

        ctx.move(to: end)
        ctx.addLine(to: p1)
        ctx.strokePath()
        ctx.move(to: end)
        ctx.addLine(to: p2)
        ctx.strokePath()
    }
}

// MARK: - Image Size Preference Key

private struct ImageSizeKey: PreferenceKey {
    static let defaultValue: CGSize = .zero
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) {
        value = nextValue()
    }
}

// MARK: - Annotation Canvas (SwiftUI)

struct AnnotationCanvasView: View {
    let annotations: [ScreenshotAnnotation]
    let imageSize: CGSize
    let isDrawing: Bool
    let drawStart: CGPoint
    let drawCurrent: CGPoint
    let selectedTool: AnnotationTool
    let selectedColor: ScreenshotAnnotColor
    let lineWidth: AnnotLineWidth

    var body: some View {
        Canvas { context, canvasSize in
            for annotation in annotations {
                drawAnnotation(annotation, in: &context, canvasSize: canvasSize)
            }

            if isDrawing {
                let start = toCanvasCoords(drawStart, canvasSize: canvasSize)
                let end = toCanvasCoords(drawCurrent, canvasSize: canvasSize)
                drawInProgress(from: start, to: end, in: &context)
            }
        }
    }

    private func toCanvasCoords(_ imgPoint: CGPoint, canvasSize: CGSize) -> CGPoint {
        guard imageSize.width > 0, imageSize.height > 0 else { return imgPoint }

        let imgRatio = imageSize.width / imageSize.height
        let canvasRatio = canvasSize.width / canvasSize.height

        var displayW: CGFloat
        var displayH: CGFloat
        var offsetX: CGFloat = 0
        var offsetY: CGFloat = 0

        if canvasRatio > imgRatio {
            displayH = canvasSize.height
            displayW = displayH * imgRatio
            offsetX = (canvasSize.width - displayW) / 2
        } else {
            displayW = canvasSize.width
            displayH = displayW / imgRatio
            offsetY = (canvasSize.height - displayH) / 2
        }

        return CGPoint(
            x: offsetX + imgPoint.x / imageSize.width * displayW,
            y: offsetY + imgPoint.y / imageSize.height * displayH
        )
    }

    private func drawAnnotation(_ ann: ScreenshotAnnotation,
                                 in context: inout GraphicsContext,
                                 canvasSize: CGSize) {
        let start = toCanvasCoords(ann.startPoint, canvasSize: canvasSize)
        let end = toCanvasCoords(ann.endPoint, canvasSize: canvasSize)
        let color = ann.color.color

        switch ann.tool {
        case .arrow:
            drawArrowPreview(from: start, to: end, color: color,
                             lineWidth: ann.lineWidth, in: &context)

        case .rect:
            let rect = CGRect(x: min(start.x, end.x), y: min(start.y, end.y),
                              width: abs(end.x - start.x), height: abs(end.y - start.y))
            context.stroke(Path(rect), with: .color(color), lineWidth: ann.lineWidth)
            context.fill(Path(rect), with: .color(color.opacity(0.12)))

        case .circle:
            let cx = (start.x + end.x) / 2
            let cy = (start.y + end.y) / 2
            let r = sqrt(pow(end.x - start.x, 2) + pow(end.y - start.y, 2)) / 2
            let circleRect = CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)
            context.stroke(Path(ellipseIn: circleRect), with: .color(color), lineWidth: ann.lineWidth)
            context.fill(Path(ellipseIn: circleRect), with: .color(color.opacity(0.12)))

        case .text:
            if let text = ann.text {
                context.draw(
                    Text(text).font(.system(size: max(12, ann.lineWidth * 3))).foregroundColor(color),
                    at: start, anchor: .bottomLeading
                )
            }

        case .highlight:
            let rect = CGRect(x: min(start.x, end.x), y: min(start.y, end.y),
                              width: abs(end.x - start.x), height: abs(end.y - start.y))
            context.fill(Path(rect), with: .color(color.opacity(0.3)))

        case .pen:
            var path = Path()
            path.move(to: start)
            path.addLine(to: end)
            context.stroke(path, with: .color(color), lineWidth: ann.lineWidth)
        }
    }

    private func drawInProgress(from start: CGPoint, to end: CGPoint,
                                 in context: inout GraphicsContext) {
        let color = selectedColor.color
        let lw = lineWidth.rawValue

        switch selectedTool {
        case .arrow:
            drawArrowPreview(from: start, to: end, color: color, lineWidth: lw, in: &context)

        case .rect:
            let rect = CGRect(x: min(start.x, end.x), y: min(start.y, end.y),
                              width: abs(end.x - start.x), height: abs(end.y - start.y))
            context.stroke(Path(rect), with: .color(color), style: StrokeStyle(lineWidth: lw, dash: [6, 4]))
            context.fill(Path(rect), with: .color(color.opacity(0.08)))

        case .circle:
            let cx = (start.x + end.x) / 2
            let cy = (start.y + end.y) / 2
            let r = sqrt(pow(end.x - start.x, 2) + pow(end.y - start.y, 2)) / 2
            let circleRect = CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)
            context.stroke(Path(ellipseIn: circleRect), with: .color(color),
                           style: StrokeStyle(lineWidth: lw, dash: [6, 4]))
            context.fill(Path(ellipseIn: circleRect), with: .color(color.opacity(0.08)))

        case .text:
            break

        case .highlight:
            let rect = CGRect(x: min(start.x, end.x), y: min(start.y, end.y),
                              width: abs(end.x - start.x), height: abs(end.y - start.y))
            context.fill(Path(rect), with: .color(color.opacity(0.15)))

        case .pen:
            var path = Path()
            path.move(to: start)
            path.addLine(to: end)
            context.stroke(path, with: .color(color), lineWidth: lw)
        }
    }

    private func drawArrowPreview(from start: CGPoint, to end: CGPoint,
                                   color: Color, lineWidth: CGFloat,
                                   in context: inout GraphicsContext) {
        var path = Path()
        path.move(to: start)
        path.addLine(to: end)
        context.stroke(path, with: .color(color), lineWidth: lineWidth)

        let dx = end.x - start.x
        let dy = end.y - start.y
        let length = sqrt(dx * dx + dy * dy)
        guard length > 0 else { return }

        let ux = dx / length
        let uy = dy / length
        let arrowLen: CGFloat = min(14, length / 3)
        let angle: CGFloat = .pi / 6

        let p1 = CGPoint(
            x: end.x - arrowLen * (ux * cos(angle) - uy * sin(angle)),
            y: end.y - arrowLen * (uy * cos(angle) + ux * sin(angle))
        )
        let p2 = CGPoint(
            x: end.x - arrowLen * (ux * cos(-angle) - uy * sin(-angle)),
            y: end.y - arrowLen * (uy * cos(-angle) + ux * sin(-angle))
        )

        var head = Path()
        head.move(to: end)
        head.addLine(to: p1)
        head.move(to: end)
        head.addLine(to: p2)
        context.stroke(head, with: .color(color), lineWidth: lineWidth)
    }
}

// MARK: - DateFormatter Extension

extension DateFormatter {
    static let screenshot: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd_HHmmss"
        return f
    }()
}
