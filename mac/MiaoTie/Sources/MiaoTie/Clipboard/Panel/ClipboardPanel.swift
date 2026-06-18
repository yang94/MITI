import AppKit
import SwiftUI
import PDFKit
import MapKit
import CoreLocation
import SceneKit
import AVKit

// MARK: - Shared Navigation State

/// Shared state for the clipboard panel, mutated directly by sendEvent
/// to avoid the NSHostingView.rootView copy problem.
final class PanelNavigationState: ObservableObject {
    @Published var selectedIndex: Int = 0
    @Published var searchFocusTrigger: Int = 0
    @Published var isPreviewVisible = false
}

// MARK: - Panel Window

final class ClipboardPanel: NSPanel, NSWindowDelegate {

    override var canBecomeKey: Bool { true }

    private let navState = PanelNavigationState()
    private let onSelectAndPaste: (ClipboardItem) -> Void
    private let onDismiss: () -> Void
    private var hostingView: NoScrollClipHostingView!

    // Dynamic Island animation frames
    private enum AnimationState { case idle, showing, hiding }
    private var targetFrame: NSRect = .zero
    private var pillFrame: NSRect = .zero
    private var animationState: AnimationState = .idle

    private let fullHeight: CGFloat = 680
    private let compactHeight: CGFloat = 420
    private let pillWidth: CGFloat = 280
    private let pillHeight: CGFloat = 44
    private var activePanelHeight: CGFloat {
        navState.isPreviewVisible ? fullHeight : compactHeight
    }

    private func animateHeightChange(previewVisible: Bool) {
        guard animationState == .idle else { return }
        let desiredHeight = previewVisible ? fullHeight : compactHeight
        let currentTop = frame.origin.y + frame.height

        guard let screen = screenContaining(frame) else { return }
        let sf = screen.frame
        let vf = screen.visibleFrame

        var newY = currentTop - desiredHeight
        var actualHeight = desiredHeight

        if newY < sf.minY {
            newY = sf.minY
            actualHeight = currentTop - newY
        }
        if newY + actualHeight > vf.maxY {
            actualHeight = vf.maxY - newY
        }

        let newFrame = NSRect(
            x: frame.origin.x,
            y: newY,
            width: frame.width,
            height: actualHeight
        )

        hostingView.lockedIntrinsicSize = frame.size
        hostingView.lockIntrinsicContentSize = true

        setFrame(newFrame, display: true, animate: false)

        hostingView.lockIntrinsicContentSize = false
        hostingView.invalidateIntrinsicContentSize()
    }

    init(onSelectAndPaste: @escaping (ClipboardItem) -> Void,
         onDismiss: @escaping () -> Void) {
        self.onSelectAndPaste = onSelectAndPaste
        self.onDismiss = onDismiss
        let screenWidth = NSScreen.main?.visibleFrame.width ?? 960
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: screenWidth, height: 325),
            styleMask: [.borderless, .resizable],
            backing: .buffered,
            defer: false
        )

        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isMovableByWindowBackground = false
        setValue(false, forKey: "movable")
        animationBehavior = .none
        hidesOnDeactivate = false
        delegate = self
        minSize = NSSize(width: 720, height: 280)

        calculateFrames()

        let panelView = ClipboardPanelView(
            navState: navState,
            onSelect: { [weak self] item in
                self?.onSelectAndPaste(item)
            },
            onDismiss: { [weak self] in
                self?.onDismiss()
            },
            moveWindow: { [weak self] deltaX, deltaY in
                guard let self else { return }
                var origin = self.frame.origin
                origin.x += deltaX
                origin.y -= deltaY
                self.setFrameOrigin(origin)
            },
            onTogglePreview: { [weak self] visible in
                self?.animateHeightChange(previewVisible: visible)
            }
        )

        hostingView = NoScrollClipHostingView(rootView: panelView)
        hostingView.autoresizingMask = [.width, .height]

        let wrapper = NSView(frame: .zero)
        wrapper.wantsLayer = true
        wrapper.layer?.cornerRadius = 22
        wrapper.layer?.cornerCurve = .continuous
        wrapper.layer?.masksToBounds = true
        wrapper.layer?.borderColor = NSColor.white.withAlphaComponent(0.12).cgColor
        wrapper.layer?.borderWidth = 0.5
        wrapper.autoresizingMask = [.width, .height]
        wrapper.addSubview(hostingView)
        hostingView.frame = wrapper.bounds
        contentView = wrapper

        // 打开通讯录前隐藏面板，避免浮动窗口遮挡
        ContactDetectionService.shared.hidePanelHandler = { [weak self] in
            self?.hidePanel()
        }
    }

    /// Returns the screen where the mouse cursor currently resides.
    /// Falls back to main screen if no screen contains the mouse.
    private static func currentMouseScreen() -> NSScreen? {
        let mouseLoc = NSEvent.mouseLocation
        return NSScreen.screens.first { $0.frame.contains(mouseLoc) } ?? NSScreen.main
    }

    private func calculateFrames() {
        guard let screen = Self.currentMouseScreen() else { return }
        let vf = screen.visibleFrame
        let sw = min(frame.width, vf.width)

        pillFrame = NSRect(
            x: vf.midX - pillWidth / 2,
            y: vf.maxY - pillHeight,
            width: pillWidth,
            height: pillHeight
        )
        targetFrame = NSRect(
            x: vf.midX - sw / 2,
            y: vf.maxY - activePanelHeight,
            width: sw,
            height: activePanelHeight
        )
    }

    // MARK: - Keyboard Events

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown {
            switch event.keyCode {
            case 53: // Esc
                onDismiss()
                return
            case 36: // Return
                ClipboardCardView.lastKeyboardNavTime = ProcessInfo.processInfo.systemUptime
                hostingView.rootView.performSelect()
                return
            case 123, 126: // Left / Up
                let _ = max(0, hostingView.rootView.filteredItemCount - 1)
                navState.selectedIndex = max(0, navState.selectedIndex - 1)
                ClipboardCardView.lastKeyboardNavTime = ProcessInfo.processInfo.systemUptime
                return
            case 124, 125: // Right / Down
                let count = hostingView.rootView.filteredItemCount
                let maxIdx = max(0, count - 1)
                navState.selectedIndex = min(navState.selectedIndex + 1, maxIdx)
                ClipboardCardView.lastKeyboardNavTime = ProcessInfo.processInfo.systemUptime
                return
            case 48: // Tab
                navState.searchFocusTrigger += 1
                return
            default:
                break
            }
        }
        super.sendEvent(event)
    }

    // MARK: - Show / Hide

    func showPanel() {
        guard animationState == .idle else { return }
        animationState = .showing
        calculateFrames()
        navState.selectedIndex = 0

        // Lock intrinsic size to the target frame so SwiftUI won't
        // auto-resize the window mid-animation.
        hostingView.lockedIntrinsicSize = targetFrame.size
        hostingView.lockIntrinsicContentSize = true

        alphaValue = 0
        setFrame(targetFrame, display: false)
        makeKeyAndOrderFront(nil)

        guard let wrapper = contentView, let wLayer = wrapper.layer else {
            alphaValue = 1
            animationState = .idle
            return
        }

        let maskLayer = CALayer()
        maskLayer.backgroundColor = NSColor.white.cgColor
        maskLayer.cornerRadius = pillHeight / 2
        maskLayer.cornerCurve = .continuous
        maskLayer.anchorPoint = CGPoint(x: 0.5, y: 0.5)

        let pillW = pillWidth, pillH = pillHeight
        maskLayer.bounds = CGRect(x: 0, y: 0, width: pillW, height: pillH)
        maskLayer.position = CGPoint(x: targetFrame.width / 2, y: targetFrame.height - pillH / 2)
        wLayer.mask = maskLayer

        // Fade in
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.10
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            animator().alphaValue = 1
        }

        // Spring expand bounds
        let speed = SettingsManager.shared.animationSpeed
        let fullBounds = NSRect(origin: .zero, size: targetFrame.size)

        let bSpring = CASpringAnimation(keyPath: "bounds")
        bSpring.fromValue = NSRect(x: 0, y: 0, width: pillW, height: pillH)
        bSpring.toValue = fullBounds
        bSpring.damping = speed.springDamping
        bSpring.stiffness = speed.springStiffness
        bSpring.mass = 1.2
        bSpring.initialVelocity = 0
        bSpring.fillMode = .forwards
        bSpring.isRemovedOnCompletion = false
        maskLayer.bounds = fullBounds
        maskLayer.add(bSpring, forKey: "expandBounds")

        let pSpring = CASpringAnimation(keyPath: "position")
        pSpring.fromValue = CGPoint(x: targetFrame.width / 2, y: targetFrame.height - pillH / 2)
        pSpring.toValue = CGPoint(x: targetFrame.width / 2, y: targetFrame.height / 2)
        pSpring.damping = speed.springDamping
        pSpring.stiffness = speed.springStiffness
        pSpring.mass = 1.2
        pSpring.initialVelocity = 0
        pSpring.fillMode = .forwards
        pSpring.isRemovedOnCompletion = false
        maskLayer.position = CGPoint(x: targetFrame.width / 2, y: targetFrame.height / 2)
        maskLayer.add(pSpring, forKey: "expandPosition")

        let rSpring = CASpringAnimation(keyPath: "cornerRadius")
        rSpring.fromValue = pillH / 2
        rSpring.toValue = 22
        rSpring.damping = speed.springDamping
        rSpring.stiffness = speed.springStiffness
        rSpring.mass = 1.2
        rSpring.initialVelocity = 0
        rSpring.fillMode = .forwards
        rSpring.isRemovedOnCompletion = false
        maskLayer.cornerRadius = 22
        maskLayer.add(rSpring, forKey: "expandCornerRadius")

        let duration = bSpring.settlingDuration
        DispatchQueue.main.asyncAfter(deadline: .now() + duration) { [weak self] in
            guard let self, self.animationState == .showing else { return }
            wLayer.mask = nil
            hostingView.lockIntrinsicContentSize = false
            hostingView.invalidateIntrinsicContentSize()
            self.animationState = .idle
            if !self.isKeyWindow { self.makeKey() }
        }
    }

    func hidePanel() {
        guard let wrapper = contentView, let wLayer = wrapper.layer else {
            orderOut(nil)
            animationState = .idle
            return
        }
        wLayer.removeAllAnimations()
        wLayer.mask = nil
        animationState = .hiding

        let wBounds = wrapper.bounds

        let maskLayer = CALayer()
        maskLayer.backgroundColor = NSColor.white.cgColor
        maskLayer.cornerRadius = 22
        maskLayer.cornerCurve = .continuous
        maskLayer.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        maskLayer.bounds = wBounds
        maskLayer.position = CGPoint(x: wBounds.width / 2, y: wBounds.height / 2)
        wLayer.mask = maskLayer

        // ── Phase 1: shrink to a narrow pill ──
        let narrowW: CGFloat = 120
        let narrowH: CGFloat = 40
        let narrowBounds = CGRect(x: 0, y: 0, width: narrowW, height: narrowH)
        let narrowCenter = CGPoint(x: wBounds.width / 2, y: wBounds.height - narrowH / 2)
        let dur = SettingsManager.shared.animationSpeed.hideDuration
        let curve = CAMediaTimingFunction(controlPoints: 0.33, 0.0, 0.67, 1.0)

        let bAnim = CABasicAnimation(keyPath: "bounds")
        bAnim.fromValue = NSRect(origin: .zero, size: wBounds.size)
        bAnim.toValue = narrowBounds
        bAnim.duration = dur
        bAnim.timingFunction = curve
        bAnim.fillMode = .forwards
        bAnim.isRemovedOnCompletion = false
        maskLayer.bounds = narrowBounds
        maskLayer.add(bAnim, forKey: "hideBounds")

        let pAnim = CABasicAnimation(keyPath: "position")
        pAnim.fromValue = CGPoint(x: wBounds.width / 2, y: wBounds.height / 2)
        pAnim.toValue = narrowCenter
        pAnim.duration = dur
        pAnim.timingFunction = curve
        pAnim.fillMode = .forwards
        pAnim.isRemovedOnCompletion = false
        maskLayer.position = narrowCenter
        maskLayer.add(pAnim, forKey: "hidePosition")

        let rAnim = CABasicAnimation(keyPath: "cornerRadius")
        rAnim.fromValue = 22
        rAnim.toValue = narrowH / 2
        rAnim.duration = dur
        rAnim.timingFunction = curve
        rAnim.fillMode = .forwards
        rAnim.isRemovedOnCompletion = false
        maskLayer.cornerRadius = narrowH / 2
        maskLayer.add(rAnim, forKey: "hideCornerRadius")

        // ── Phase 2: spring to a 200×36 pill overlay ──
        let popW: CGFloat = 200
        let popH: CGFloat = 36
        let popBounds = CGRect(x: 0, y: 0, width: popW, height: popH)
        let popCenter = CGPoint(x: wBounds.width / 2, y: wBounds.height - popH / 2)

        let firstItem = ClipboardManager.shared.items.first

        // Pre-create overlay view to avoid allocation during animation
        let pillOverlay: NSView? = {
            guard let item = firstItem else { return nil }
            return Self.makeCopyPillOverlay(for: item, pillSize: popBounds.size)
        }()

        DispatchQueue.main.asyncAfter(deadline: .now() + dur) { [weak self] in
            guard let self else { return }

            // Hide hostingView so only the overlay pill is visible
            hostingView.isHidden = true

            // Add pre-created overlay to wrapper
            if let overlay = pillOverlay {
                overlay.frame = NSRect(
                    x: (wBounds.width - popW) / 2,
                    y: wBounds.height - popH,
                    width: popW,
                    height: popH
                )
                wrapper.addSubview(overlay, positioned: .above, relativeTo: nil)
                overlay.layer?.opacity = 0
                overlay.layer?.opacity = 1 // implicit fade-in
            }

            // Spring expand — CopyPillPanel stiffness/damping, heavier mass for visible settle
            let bSpring = CASpringAnimation(keyPath: "bounds")
            bSpring.fromValue = narrowBounds
            bSpring.toValue = popBounds
            bSpring.stiffness = 300; bSpring.damping = 22
            bSpring.mass = 1.8; bSpring.initialVelocity = 0
            bSpring.fillMode = .forwards
            bSpring.isRemovedOnCompletion = false
            maskLayer.bounds = popBounds
            maskLayer.add(bSpring, forKey: "popBounds")

            let pSpring = CASpringAnimation(keyPath: "position")
            pSpring.fromValue = narrowCenter
            pSpring.toValue = popCenter
            pSpring.stiffness = 300; pSpring.damping = 22
            pSpring.mass = 1.8; pSpring.initialVelocity = 0
            pSpring.fillMode = .forwards
            pSpring.isRemovedOnCompletion = false
            maskLayer.position = popCenter
            maskLayer.add(pSpring, forKey: "popPosition")

            CATransaction.begin()
            CATransaction.setDisableActions(true)
            maskLayer.cornerRadius = popH / 2
            CATransaction.commit()

            // Hold the pill visible for at least 0.55 s before fading
            let springDur = bSpring.settlingDuration
            let visibleHold: CFTimeInterval = 0.55
            let preFadeDelay = max(springDur, visibleHold)

            DispatchQueue.main.asyncAfter(deadline: .now() + preFadeDelay) {
                NSAnimationContext.runAnimationGroup { ctx in
                    ctx.duration = 0.4
                    ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.4, 0.0, 1.0, 1.0)
                    self.animator().alphaValue = 0
                } completionHandler: {
                    pillOverlay?.removeFromSuperview()
                    self.hostingView.isHidden = false
                    self.orderOut(nil)
                    self.alphaValue = 1
                    wLayer.mask = nil
                    self.animationState = .idle
                }
            }
        }
    }

    // MARK: - Pill Overlay

    /// Builds a pill overlay with source-app icon, text, and type badge — pure AppKit for zero-overhead rendering.
    /// Matches CopyPillPanel layout: [appIcon] text… [typeBadge]
    private static func makeCopyPillOverlay(for item: ClipboardItem, pillSize: CGSize) -> NSView {
        let container = NSView(frame: NSRect(origin: .zero, size: pillSize))
        container.wantsLayer = true
        container.layer?.backgroundColor = NSColor(white: 0.17, alpha: 0.92).cgColor
        container.layer?.cornerRadius = pillSize.height / 2
        container.layer?.borderColor = NSColor.white.withAlphaComponent(0.12).cgColor
        container.layer?.borderWidth = 0.5

        // Source app icon (left)
        let iconView = NSImageView(frame: NSRect(x: 12, y: 11, width: 14, height: 14))
        iconView.imageScaling = .scaleProportionallyUpOrDown
        if let bundleID = item.sourceBundleID,
           let icon = SourceAppIconCache.shared.icon(for: bundleID) {
            iconView.image = icon
        }
        container.addSubview(iconView)

        // Type badge (right) — matches CopyPillPanel PillContentView type icon
        // Prefer brand image (e.g. Swift bird) over SF Symbol (e.g. Apple logo)
        let typeBadge = NSImageView(frame: NSRect(x: pillSize.width - 24, y: 12, width: 14, height: 12))
        typeBadge.imageScaling = .scaleProportionallyUpOrDown
        if let brandImg = item.type.brandImage {
            typeBadge.image = brandImg
        } else {
            typeBadge.image = NSImage(
                systemSymbolName: item.type.sfSymbol,
                accessibilityDescription: nil
            )
            typeBadge.contentTintColor = item.type.tintColor
        }
        container.addSubview(typeBadge)

        // Text label (center, between icon and badge)
        let text = displayTextForPillItem(item)
        let label = NSTextField(labelWithString: text)
        label.font = .systemFont(ofSize: 11, weight: .medium)
        label.textColor = NSColor.white.withAlphaComponent(0.9)
        label.lineBreakMode = .byTruncatingTail
        label.maximumNumberOfLines = 1
        label.frame = NSRect(x: 29, y: 10.5, width: pillSize.width - 57, height: 15)
        container.addSubview(label)

        return container
    }

    private static func displayTextForPillItem(_ item: ClipboardItem) -> String {
        if item.imageData != nil {
            return "已复制图片"
        }
        if item.content.hasPrefix("/") && FileManager.default.fileExists(atPath: item.content) {
            let name = (item.content as NSString).lastPathComponent
            var isDir: ObjCBool = false
            FileManager.default.fileExists(atPath: item.content, isDirectory: &isDir)
//            let prefix = isDir.boolValue ? "📁 " : "📄 "
            return name
        }
        let trimmed = item.content
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
        if trimmed.count > 30 {
            return String(trimmed.prefix(27)) + "…"
        }
        return trimmed
    }

    // MARK: - Drag Constraint

    /// Returns the screen whose coordinate space best contains the given rect (midpoint test).
    /// Falls back to the screen under the mouse, then main screen.
    private func screenContaining(_ rect: NSRect) -> NSScreen? {
        let mid = NSPoint(x: rect.midX, y: rect.midY)
        return NSScreen.screens.first { NSMouseInRect(mid, $0.frame, false) }
            ?? Self.currentMouseScreen()
    }

    private func clampOrigin(_ point: NSPoint, for screen: NSScreen, newHeight: CGFloat? = nil) -> NSPoint {
        let vf = screen.visibleFrame
        let sf = screen.frame
        let w = frame.width
        let h = newHeight ?? frame.height

        let clampedX = max(vf.minX, min(point.x, vf.maxX - w))
        let clampedY = max(sf.minY, min(point.y, vf.maxY - h))

        return NSPoint(x: clampedX, y: clampedY)
    }

    override func setFrameOrigin(_ point: NSPoint) {
        let proposed = NSRect(origin: point, size: frame.size)
        guard let screen = screenContaining(proposed) else {
            super.setFrameOrigin(point)
            return
        }
        super.setFrameOrigin(clampOrigin(point, for: screen))
    }

    override func setFrame(_ frameRect: NSRect, display displayFlag: Bool, animate animateFlag: Bool) {
        guard let screen = screenContaining(frameRect) else {
            super.setFrame(frameRect, display: displayFlag, animate: animateFlag)
            return
        }
        let clampedOrigin = clampOrigin(frameRect.origin, for: screen, newHeight: frameRect.size.height)
        super.setFrame(NSRect(origin: clampedOrigin, size: frameRect.size), display: displayFlag, animate: animateFlag)
    }

    override func setFrame(_ frameRect: NSRect, display displayFlag: Bool) {
        guard let screen = screenContaining(frameRect) else {
            super.setFrame(frameRect, display: displayFlag)
            return
        }
        let clampedOrigin = clampOrigin(frameRect.origin, for: screen, newHeight: frameRect.size.height)
        super.setFrame(NSRect(origin: clampedOrigin, size: frameRect.size), display: displayFlag)
    }
}
// MARK: - Custom HostingView (keyboard handling)

/// Keyboard is handled via sendEvent override in ClipboardPanel (window-level),
/// which preserves key repeat for held-down arrow keys.
final class NoScrollClipHostingView: NSHostingView<ClipboardPanelView> {
    override var acceptsFirstResponder: Bool { true }

    override var mouseDownCanMoveWindow: Bool { false }

    /// Lock to prevent SwiftUI layout changes from triggering NSWindow auto-resize
    /// during programmatic window-frame animations.
    var lockIntrinsicContentSize = false
    var lockedIntrinsicSize: NSSize = .zero

    override var intrinsicContentSize: NSSize {
        lockIntrinsicContentSize ? lockedIntrinsicSize : super.intrinsicContentSize
    }

    override func becomeFirstResponder() -> Bool {
        let result = super.becomeFirstResponder()
        if result {
            window?.makeFirstResponder(self)
        }
        return result
    }
}

// MARK: - Type Icon Helper View

/// Displays the type badge icon — prefers brand image (Swift bird, Android) over SF Symbol.
struct TypeIconView: View {
    let item: ClipboardItem
    var size: CGFloat = 11
    var opacity: CGFloat = 1.0

    var body: some View {
        if let brandImg = item.type.brandImage {
            Image(nsImage: brandImg)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: size + 5, height: size + 5)
        } else {
            Image(systemName: item.type.sfSymbol)
                .font(.system(size: size, weight: .medium))
                .foregroundColor(Color(nsColor: item.type.tintColor).opacity(opacity))
                .frame(width: 16, height: 16)
        }
    }
}

// MARK: - Main SwiftUI View

struct ClipboardPanelView: View {
    @ObservedObject private var manager = ClipboardManager.shared
    @ObservedObject private var navState: PanelNavigationState
    @ObservedObject private var settings = SettingsManager.shared
    @FocusState private var isSearchFocused: Bool
    @State private var searchText = ""
    @StateObject private var previewLoader = PreviewContentLoader()
    @State private var asyncPreviewImage: NSImage?
    @State private var asyncPreviewImageId: UUID?
    @State private var imageAnalysisResult: ImageAnalysisResult?
    @State private var imageAnalysisId: UUID?
    @State private var isAnalyzingImage = false
    @State private var cachedFileInfo = CachedFileInfo.empty
    @StateObject private var webPreviewState = WebPreviewState()

    // Filter Groups
    @Namespace private var filterNamespace
    private var filterGroups: [(label: String, icon: String, types: Set<ClipboardContentType>)] {
        settings.activeFilterGroups
    }
    @State private var activeFilterIndex: Int = 0

    // Smart Search
    @ObservedObject private var searchService = SearchService.shared
    @State private var searchFilterState = SearchFilterState.default

    let onSelect: (ClipboardItem) -> Void
    let onDismiss: () -> Void
    let moveWindow: (CGFloat, CGFloat) -> Void
    let onTogglePreview: (Bool) -> Void

    init(navState: PanelNavigationState,
         onSelect: @escaping (ClipboardItem) -> Void,
         onDismiss: @escaping () -> Void,
         moveWindow: @escaping (CGFloat, CGFloat) -> Void,
         onTogglePreview: @escaping (Bool) -> Void) {
        self.navState = navState
        self.onSelect = onSelect
        self.onDismiss = onDismiss
        self.moveWindow = moveWindow
        self.onTogglePreview = onTogglePreview
    }

    // MARK: - Computed Properties

    private var filteredItems: [ClipboardItem] {
        var items = searchService.filterItems(
            manager.items,
            query: searchText,
            filter: searchFilterState
        )
        if activeFilterIndex > 0 {
            let types = filterGroups[activeFilterIndex].types
            items = items.filter { types.contains($0.type) }
        }
        return items
    }

    private var safeSelectedIndex: Int {
        if filteredItems.isEmpty { return 0 }
        return min(max(navState.selectedIndex, 0), filteredItems.count - 1)
    }

    /// Exposed for sendEvent to check item count.
    var filteredItemCount: Int { filteredItems.count }

    // MARK: - Body

    var body: some View {
        ZStack(alignment: .top) {
            glassBackground

            // When preview is hidden, maxHeight is nil so the VStack sizes
            // to its content; when preview is visible, maxHeight becomes
            // .infinity so the VStack fills the full panel height.
            // alignment: .top ensures header/search/filter stay anchored.
            VStack(spacing: 0) {
                headerView
                searchBar
                filterBar

                Spacer().frame(height: 12)

                if filteredItems.isEmpty {
                    emptyState
                        .frame(maxHeight: .infinity)
                } else {
                    cardScrollView

                    Spacer().frame(height: 4)

                    previewToggleButton

                    if navState.isPreviewVisible {
                        Spacer().frame(height: 8)
                        previewPane
                    }
                }

                Spacer().frame(height: 8)

                footerView
                    .padding(.horizontal, 20)
                    .padding(.bottom, 12)
            }
            .frame(maxHeight: navState.isPreviewVisible ? .infinity : nil, alignment: .top)
        }
        .frame(minWidth: 720, idealWidth: NSScreen.main?.visibleFrame.width ?? 960, maxWidth: .infinity,
               maxHeight: .infinity)
        .animation(nil, value: navState.isPreviewVisible)
        .onChange(of: navState.selectedIndex) { [navState] _, newVal in
            let maxIdx = max(0, filteredItems.count - 1)
            if newVal > maxIdx {
                navState.selectedIndex = maxIdx
            }
        }
        .onChange(of: safeSelectedIndex) { _, newIndex in
            triggerContactDetection(at: newIndex)
        }
        .onChange(of: filteredItems.count) {
            triggerContactDetection(at: safeSelectedIndex)
        }
        .onAppear {
            triggerContactDetection(at: safeSelectedIndex)
        }
        .onChange(of: navState.searchFocusTrigger) {
            isSearchFocused = true
        }
        .onAppear {
            manager.startMonitoring()
            searchService.updateSourceApps(from: manager.items)
        }
        .onChange(of: manager.items.count) {
            searchService.updateSourceApps(from: manager.items)
        }
        .onSubmit(of: .search) {
            if !searchText.isEmpty {
                searchService.addToHistory(query: searchText)
            }
            isSearchFocused = false
        }
    }

    /// 触发选中项的联系人检测分析
    private func triggerContactDetection(at index: Int) {
        guard !filteredItems.isEmpty, index < filteredItems.count else {
            ContactDetectionService.shared.analyzeItem(ClipboardItem(content: ""))
            return
        }
        ContactDetectionService.shared.analyzeItem(filteredItems[index])
    }

    /// Called from sendEvent for Return key.
    func performSelect() {
        guard !filteredItems.isEmpty else { return }
        onSelect(filteredItems[safeSelectedIndex])
    }

    // MARK: - Glass Background

    private var glassBackground: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(.ultraThinMaterial)
                .shadow(color: .black.opacity(0.22), radius: 45, x: 0, y: 18)
                .shadow(color: .black.opacity(0.10), radius: 8, x: 0, y: 4)

            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    LinearGradient(
                        stops: [
                            .init(color: .white.opacity(0.10), location: 0),
                            .init(color: .white.opacity(0.03), location: 0.30),
                            .init(color: .clear, location: 1),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(borderGradient, lineWidth: 0.8)
                .opacity(0.75)

            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .inset(by: 1)
                .stroke(.white.opacity(0.10), lineWidth: 0.5)
        }
    }

    private var borderGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(NSColor(calibratedRed: 0.4, green: 0.5, blue: 1.0, alpha: 0.45)),
                Color(NSColor(calibratedRed: 0.7, green: 0.4, blue: 1.0, alpha: 0.30)),
                Color(NSColor(calibratedRed: 0.4, green: 0.6, blue: 1.0, alpha: 0.40)),
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    // MARK: - Header

    private var headerView: some View {
        HStack(spacing: 12) {
            appIconView
            VStack(alignment: .leading, spacing: 1) {
                Text("妙贴灵动板")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.primary)
                Text("剪贴板历史与快捷操作")
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary.opacity(0.6))
            }
            Spacer()
        }
        .padding(.horizontal, 28)
        .padding(.top, 28)
        .padding(.bottom, 14)
    }

    private var appIconView: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(appIconGradient)
                .frame(width: 32, height: 32)

            if let path = Bundle.main.path(forResource: "AppIcon", ofType: "jpeg"),
               let img = NSImage(contentsOfFile: path) {
                Image(nsImage: img)
                    .resizable()
                    .frame(width: 32, height: 32)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            } else {
                Image(systemName: "square.grid.2x2.fill")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(.white)
            }
        }
    }

    private var appIconGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(NSColor(calibratedRed: 0.35, green: 0.45, blue: 0.95, alpha: 1)),
                Color(NSColor(calibratedRed: 0.60, green: 0.35, blue: 0.95, alpha: 1)),
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    // MARK: - Search Bar + Filter Pills

    private var searchBar: some View {
        HStack(spacing: 10) {
            // Search field
            searchField

            // Filter capsule switcher
            filterCapsule

            Spacer(minLength: 0)

            // Double-tap Ctrl badge
            HStack(spacing: 3) {
                Image(systemName: "control")
                    .font(.system(size: 9, weight: .semibold))
                Text("×2")
                    .font(.system(size: 10.5, weight: .semibold))
            }
            .foregroundColor(.secondary.opacity(0.35))
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 7))
            .overlay(
                RoundedRectangle(cornerRadius: 7)
                    .stroke(.white.opacity(0.05), lineWidth: 0.5)
            )
        }
        .padding(.horizontal, 20)
        .padding(.top, 4)
    }

    private var filterCapsule: some View {
        HStack(spacing: 0) {
            ForEach(Array(filterGroups.enumerated()), id: \.offset) { idx, group in
                HStack(spacing: 4) {
                    Image(systemName: group.icon)
                        .font(.system(size: 10, weight: .medium))
                    Text(group.label)
                        .font(.system(size: 11.5, weight: activeFilterIndex == idx ? .semibold : .medium))
                }
                .foregroundColor(activeFilterIndex == idx ? .white : .secondary.opacity(0.55))
                .padding(.horizontal, 13)
                .padding(.vertical, 6.5)
                .background {
                    if activeFilterIndex == idx {
                        ZStack {
                            Capsule()
                                .fill(acmeGradient)
                            Capsule()
                                .inset(by: 0.5)
                                .stroke(.white.opacity(0.15), lineWidth: 0.5)
                        }
                        .shadow(color: Color(NSColor(calibratedRed: 0.4, green: 0.45, blue: 0.95, alpha: 0.35)), radius: 8, x: 0, y: 3)
                        .matchedGeometryEffect(id: "filterIndicator", in: filterNamespace)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    withAnimation(.spring(response: settings.animationSpeed.response, dampingFraction: settings.animationSpeed.dampingFraction)) {
                        activeFilterIndex = idx
                        navState.selectedIndex = 0
                    }
                }
            }
        }
        .padding(3)
        .background(
            Capsule()
                .fill(.ultraThinMaterial)
        )
        .overlay(
            Capsule()
                .strokeBorder(.white.opacity(0.08), lineWidth: 0.5)
        )
    }

    // MARK: - Search Field

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11.5, weight: .medium))
                .foregroundColor(isSearchFocused ? DesignSystem.accent : .secondary.opacity(0.45))
                .scaleEffect(isSearchFocused ? 1.05 : 1.0)

            TextField("搜索...", text: $searchText)
                .textFieldStyle(.plain)
                .font(.system(size: 12.5))
                .focused($isSearchFocused)
                .onChange(of: searchText) {
                    navState.selectedIndex = 0
                }

            if !searchText.isEmpty {
                Button { searchText = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary.opacity(0.45))
                }
                .buttonStyle(.borderless)
                .focusable(false)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 11)
                .fill(.ultraThinMaterial)
                .shadow(color: .black.opacity(0.04), radius: 3, x: 0, y: 1)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11)
                .stroke(
                    isSearchFocused
                        ? DesignSystem.accent.opacity(0.35)
                        : Color.white.opacity(0.08),
                    lineWidth: isSearchFocused ? 1 : 0.5
                )
        )
        .animation(
            .spring(
                response: settings.animationSpeed.response * 0.625,
                dampingFraction: 0.8
            ),
            value: isSearchFocused
        )
    }

    // MARK: - Inline Filter Bar (always visible)

    private var filterBar: some View {
        VStack(alignment: .leading, spacing: 4) {
            // Search history chips — only when field is focused
            if isSearchFocused {
                searchHistoryRow
            }

            // Date range + Source apps — same row
            HStack(spacing: 0) {
                // Date range chips
                HStack(spacing: 5) {
                    ForEach(SearchDateRange.allCases) { range in
                        dateRangeChip(range)
                    }
                }

                // Separator
                if !searchService.sourceApps.isEmpty {
                    Rectangle()
                        .fill(.white.opacity(0.08))
                        .frame(width: 1, height: 18)
                        .padding(.horizontal, 10)
                }

                // Source app icons (scrollable)
                if !searchService.sourceApps.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 4) {
                            ForEach(Array(searchService.sourceApps.prefix(12))) { app in
                                sourceAppChip(app)
                            }
                        }
                    }
                }

                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 4)
        .animation(.easeInOut(duration: 0.15), value: isSearchFocused)
    }

    // MARK: - Search History Row

    private var searchHistoryRow: some View {
        let entries = searchService.suggestions(for: searchText).prefix(5)

        return Group {
            if !entries.isEmpty {
                HStack(spacing: 5) {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 8.5))
                        .foregroundColor(.secondary.opacity(0.3))

                    ForEach(entries) { entry in
                        Button {
                            searchText = entry.query
                            navState.selectedIndex = 0
                        } label: {
                            HStack(spacing: 3) {
                                Image(systemName: "clock")
                                    .font(.system(size: 7))
                                Text(entry.query)
                                    .font(.system(size: 10.5, weight: .medium))
                                    .lineLimit(1)
                            }
                            .foregroundColor(.secondary.opacity(0.55))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(
                                Capsule()
                                    .fill(.ultraThinMaterial)
                            )
                        }
                        .buttonStyle(.borderless)
                        .focusable(false)
                    }

                    Button {
                        searchService.clearHistory()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 9))
                            .foregroundColor(.secondary.opacity(0.3))
                    }
                    .buttonStyle(.borderless)
                    .focusable(false)

                    Spacer(minLength: 0)
                }
                .transition(.opacity)
            }
        }
    }

    // MARK: - Date Range Chip

    private func dateRangeChip(_ range: SearchDateRange) -> some View {
        let isActive = searchFilterState.dateRange == range

        return Button {
            withAnimation(.spring(
                response: settings.animationSpeed.response * 0.5,
                dampingFraction: 0.85
            )) {
                searchFilterState.dateRange = range
                navState.selectedIndex = 0
            }
        } label: {
            HStack(spacing: 3) {
                Image(systemName: range.sfSymbol)
                    .font(.system(size: 8.5, weight: .medium))
                Text(range.label)
                    .font(.system(size: 11, weight: isActive ? .semibold : .medium))
            }
            .foregroundColor(isActive ? .white : .secondary.opacity(0.5))
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background {
                if isActive {
                    Capsule()
                        .fill(acmeGradient)
                } else {
                    Capsule()
                        .fill(Color.white.opacity(0.05))
                }
            }
            .overlay(
                Capsule()
                    .strokeBorder(
                        isActive ? Color.clear : Color.white.opacity(0.08),
                        lineWidth: 0.5
                    )
            )
        }
        .buttonStyle(.borderless)
        .focusable(false)
    }

    // MARK: - Source App Chip (compact; expanded name when selected)

    private func sourceAppChip(_ app: SearchService.SourceAppInfo) -> some View {
        let isSelected = searchFilterState.sourceBundleID == app.bundleID

        return Button {
            withAnimation(.spring(
                response: settings.animationSpeed.response * 0.5,
                dampingFraction: 0.85
            )) {
                searchFilterState.sourceBundleID = isSelected ? nil : app.bundleID
                navState.selectedIndex = 0
            }
        } label: {
            HStack(spacing: 3) {
                // App icon
                if let icon = searchService.resolveAppIcon(for: app.bundleID) {
                    Image(nsImage: icon)
                        .resizable()
                        .frame(width: 16, height: 16)
                        .clipShape(RoundedRectangle(cornerRadius: 3.5))
                } else {
                    Image(systemName: "app.fill")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary.opacity(0.4))
                }

                // Show full name when selected, count only otherwise
                if isSelected {
                    Text(app.name)
                        .font(.system(size: 11, weight: .semibold))
                        .lineLimit(1)
                        .layoutPriority(1)
                }

                Text("\(app.count)")
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .foregroundColor(isSelected ? .white.opacity(0.9) : .secondary.opacity(0.4))
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .background {
                if isSelected {
                    Capsule()
                        .fill(acmeGradient)
                } else {
                    Capsule()
                        .fill(Color.white.opacity(0.05))
                }
            }
            .overlay(
                Capsule()
                    .strokeBorder(
                        isSelected ? Color.clear : Color.white.opacity(0.08),
                        lineWidth: 0.5
                    )
            )
        }
        .buttonStyle(.borderless)
        .focusable(false)
        .help(app.name)
    }

    // MARK: - Preview Toggle Button

    private var previewToggleButton: some View {
        Button(action: {
            let newValue = !navState.isPreviewVisible
            if newValue {
                // Expand: resize window first, then show content
                onTogglePreview(true)
                navState.isPreviewVisible = true
            } else {
                // Collapse: hide content first, then resize window
                navState.isPreviewVisible = false
                onTogglePreview(false)
            }
        }) {
            HStack(spacing: 5) {
                Image(systemName: navState.isPreviewVisible ? "eye.slash" : "eye")
                    .font(.system(size: 10, weight: .medium))
                Text(navState.isPreviewVisible ? "隐藏预览" : "显示预览")
                    .font(.system(size: 10.5, weight: .medium))
            }
            .foregroundColor(.secondary.opacity(0.45))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(.ultraThinMaterial)
            .clipShape(Capsule())
        }
        .buttonStyle(.borderless)
        .focusable(false)
        .padding(.horizontal, 20)
    }

    // MARK: - Preview Pane

    private var previewPane: some View {
        let item = filteredItems[safeSelectedIndex]
        let info = cachedFileInfo
        let isCurrentItem = info.itemId == item.id

        return VStack(spacing: 0) {
            // Header bar
            HStack(spacing: 8) {
                TypeIconView(item: item, size: 11)

                Text(item.displayLabel)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(.primary.opacity(0.7))

                let meta = isCurrentItem ? info.metadataStr : ""
                if !meta.isEmpty {
                    Circle().fill(.secondary.opacity(0.3)).frame(width: 3, height: 3)
                    Text(meta)
                        .font(.system(size: 10))
                        .foregroundColor(.secondary.opacity(0.5))
                }

                Spacer()

                Text(PreviewHelpers.previewTimeString(from: item.timestamp))
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundColor(.secondary.opacity(0.45))

                Button(action: {
                    navState.isPreviewVisible = false
                    onTogglePreview(false)
                }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(.secondary.opacity(0.35))
                }
                .buttonStyle(.borderless)
                .focusable(false)
                .help("隐藏预览")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)

            Divider().opacity(0.2)

            // Content area
            if item.imageData != nil {
                if let img = asyncPreviewImage, asyncPreviewImageId == item.id {
                    imagePreviewContent(img, item: item, info: isCurrentItem ? info : nil)
                        .transition(.opacity.animation(.easeInOut(duration: 0.15)))
                } else {
                    loadingSkeleton
                }
            } else if let path = isCurrentItem ? info.resolvedPath : nil {
                if previewLoader.isLoading {
                    loadingSkeleton
                } else {
                    previewFileContent(filePath: path, item: item, info: info)
                }
            } else if item.type == .url {
                urlPreviewContent(item: item)
            } else if item.type == .markdown {
                markdownPreviewContent(item: item)
            } else if item.type == .address {
                addressPreviewContent(item: item)
            } else {
                textPreviewContent(item: item)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 20)
        .animation(.easeInOut(duration: 0.15), value: asyncPreviewImageId)
        .id(item.id)
        .task(id: item.id) {
            // Reset all preview state immediately to avoid stale data
            // when switching between filter tabs
            previewLoader.cancel()
            asyncPreviewImage = nil
            asyncPreviewImageId = nil
            imageAnalysisResult = nil
            imageAnalysisId = nil
            isAnalyzingImage = false
            cachedFileInfo = CachedFileInfo.empty

            // 1. Pre-compute file metadata on background
            let info = await CachedFileInfo.compute(for: item)
            guard !Task.isCancelled else { return }
            cachedFileInfo = info

            // 2. Async file preview loading
            if let path = info.resolvedPath {
                previewLoader.load(for: item, resolvedPath: path, ext: info.ext)
            }

            // 3. Async image decode + analysis
            if let data = item.imageData, !data.isEmpty {
                // 3a. Load full-resolution image for preview display
                let fullImage = await ImageDecodeCache.shared.loadImage(for: item.id, data: data)
                guard !Task.isCancelled else { return }
                if let decodedImage = fullImage {
                    asyncPreviewImage = decodedImage
                    asyncPreviewImageId = item.id

                    // 3b. Analyze image
                    isAnalyzingImage = true
                    let result = await ImageAnalyzer.analyze(image: decodedImage)
                    guard !Task.isCancelled else { return }
                    imageAnalysisResult = result
                    imageAnalysisId = item.id
                    isAnalyzingImage = false
                }
            } else {
                asyncPreviewImage = nil
                asyncPreviewImageId = nil
                imageAnalysisResult = nil
                imageAnalysisId = nil
                isAnalyzingImage = false
            }

            // 4. Geocode address
            if item.type == .address {
                previewLoader.geocode(address: item.content)
            }

            // 5. Fetch web page metadata
            if item.type == .url {
                webPreviewState.fetchMetadata(for: item.content)
            }
        }
    }

    // MARK: - Loading Skeleton

    private var loadingSkeleton: some View {
        VStack(spacing: 10) {
            Spacer()
            ProgressView()
                .scaleEffect(0.7)
                .opacity(0.5)
            Text("加载预览…")
                .font(.system(size: 11))
                .foregroundColor(.secondary.opacity(0.4))
            Spacer()
        }
        .frame(minHeight: 250, maxHeight: .infinity)
        .frame(maxWidth: .infinity)
    }

    // MARK: - Preview Content — Image

    private func imagePreviewContent(_ image: NSImage, item: ClipboardItem,
                                      info: CachedFileInfo? = nil) -> some View {
        let imgSize = image.size
        let pixelInfo = imgSize.width > 0 && imgSize.height > 0
            ? "\(Int(imgSize.width))×\(Int(imgSize.height))"
            : ""
        let hasInsight = imageAnalysisId == item.id
            && imageAnalysisResult?.hasAnyResult == true

        return VStack(spacing: 0) {
            HStack(spacing: 0) {
                // Left: image
                imagePreviewLeftPane(image: image, pixelInfo: pixelInfo,
                                     fileSize: info?.fileSizeStr, item: item)

                // Right: analysis insight panel
                if hasInsight {
                    Divider().opacity(0.15)

                    imageInsightPane(item: item)
                } else if isAnalyzingImage && imageAnalysisId == nil {
                    Divider().opacity(0.15)

                    imageAnalyzingPane(tintColor: item.type.tintColor)
                }
            }

            // Bottom info bar
            if !pixelInfo.isEmpty {
                imageBottomBar(pixelInfo: pixelInfo, fileSize: info?.fileSizeStr,
                               filePath: info?.resolvedPath, item: item)
            }
        }
        .frame(minHeight: 250, maxHeight: .infinity)
    }

    private func imagePreviewLeftPane(image: NSImage, pixelInfo: String,
                                       fileSize: String?, item: ClipboardItem) -> some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            Image(nsImage: image)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(8)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func imageInsightPane(item: ClipboardItem) -> some View {
        VStack(spacing: 0) {
            // Header
            HStack(spacing: 5) {
                Image(systemName: "sparkles")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(Color(nsColor: item.type.tintColor).opacity(0.7))
                Text("图片洞察")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(Color(nsColor: item.type.tintColor).opacity(0.85))
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            Divider().opacity(0.1)

            if let result = imageAnalysisResult {
                ImageInsightView(analysis: result, tintColor: item.type.tintColor)
            }
        }
        .frame(width: 220)
        .frame(maxHeight: .infinity)
    }

    private func imageAnalyzingPane(tintColor: NSColor) -> some View {
        VStack(spacing: 8) {
            ProgressView()
                .scaleEffect(0.7)
                .opacity(0.6)
            Text("正在分析图片…")
                .font(.system(size: 10.5))
                .foregroundColor(Color(nsColor: tintColor).opacity(0.5))
        }
        .frame(width: 220)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func imageBottomBar(pixelInfo: String, fileSize: String?,
                                 filePath: String?, item: ClipboardItem) -> some View {
        HStack {
            if let fileSize = fileSize {
                Text(fileSize)
                    .font(.system(size: 9.5, design: .monospaced))
                    .foregroundColor(.secondary.opacity(0.5))
            }
            Spacer()
            Text(pixelInfo)
                .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                .foregroundColor(.secondary.opacity(0.5))
            if let filePath = filePath {
                finderRevealButton(filePath: filePath, tintColor: item.type.tintColor)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
    }

    // MARK: - Preview Content — File Dispatch

    @ViewBuilder
    private func previewFileContent(filePath path: String, item: ClipboardItem,
                                     info: CachedFileInfo) -> some View {
        let ext = info.ext ?? ""

        if ext == "pdf" {
            pdfPreviewContent(filePath: path, item: item, info: info)
        } else if PreviewHelpers.is3DModelFile(ext: ext) {
            model3dPreviewContent(filePath: path, item: item, info: info)
        } else if PreviewHelpers.isVideoFile(ext: ext) {
            videoPreviewContent(filePath: path, item: item, info: info)
        } else if PreviewHelpers.isMarkdownFile(ext: ext) {
            fileMarkdownPreviewContent(filePath: path, item: item, info: info)
        } else if PreviewHelpers.isTextReadableFile(ext: ext) {
            fileTextPreviewContent(filePath: path, item: item, info: info)
        } else {
            fileMetadataContent(filePath: path, item: item, info: info)
        }
    }

    // MARK: - Preview Content — 3D Model

    private func model3dPreviewContent(filePath path: String, item: ClipboardItem,
                                       info: CachedFileInfo) -> some View {
        let fileName = info.fileName ?? (path as NSString).lastPathComponent
        let fileSize = info.fileSizeStr ?? ""
        let ext = (info.ext ?? "").uppercased()

        return VStack(spacing: 0) {
            Model3DView(filePath: path)
                .frame(minHeight: 250, maxHeight: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 10))

            HStack {
                Text(ext)
                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(Color(nsColor: ClipboardContentType.model3d.tintColor).opacity(0.7))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color(nsColor: ClipboardContentType.model3d.tintColor).opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 3))
                Text(fileName)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.secondary.opacity(0.6))
                    .lineLimit(1)
                Spacer()
                if !fileSize.isEmpty {
                    Text(fileSize)
                        .font(.system(size: 9.5, design: .monospaced))
                        .foregroundColor(.secondary.opacity(0.4))
                }
                finderRevealButton(filePath: path, tintColor: item.type.tintColor)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
        }
    }

    // MARK: - Preview Content — Video

    private func videoPreviewContent(filePath path: String, item: ClipboardItem,
                                      info: CachedFileInfo) -> some View {
        let fileName = info.fileName ?? (path as NSString).lastPathComponent
        let fileSize = info.fileSizeStr ?? ""
        let ext = (info.ext ?? "").uppercased()
        let url = URL(fileURLWithPath: path)

        return VStack(spacing: 0) {
            ClearVideoPlayer(url: url)
                .frame(minHeight: 200, maxHeight: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 10))

            HStack {
                Text(ext)
                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(Color(nsColor: ClipboardContentType.video.tintColor).opacity(0.7))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color(nsColor: ClipboardContentType.video.tintColor).opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 3))
                Text(fileName)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.secondary.opacity(0.6))
                    .lineLimit(1)
                Spacer()
                if !fileSize.isEmpty {
                    Text(fileSize)
                        .font(.system(size: 9.5, design: .monospaced))
                        .foregroundColor(.secondary.opacity(0.4))
                }
                finderRevealButton(filePath: path, tintColor: item.type.tintColor)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
        }
    }

    // MARK: - Preview Content — PDF

    private func pdfPreviewContent(filePath path: String, item: ClipboardItem,
                                    info: CachedFileInfo) -> some View {
        let thumbs = previewLoader.pdfPageThumbnails
        let pageCount = thumbs.count
        let fileSize = info.fileSizeStr ?? ""
        let fileName = info.fileName ?? (path as NSString).lastPathComponent

        return VStack(spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "doc.text.fill")
                    .font(.system(size: 10))
                    .foregroundColor(.red.opacity(0.7))
                Text(fileName)
                    .font(.system(size: 10.5))
                    .foregroundColor(.primary.opacity(0.7))
                    .lineLimit(1)
                Spacer()
                Text("\(pageCount) 页")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary.opacity(0.5))
                if !fileSize.isEmpty {
                    Text("·")
                        .foregroundColor(.secondary.opacity(0.3))
                    Text(fileSize)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(.secondary.opacity(0.5))
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)

            Divider().opacity(0.1)

            if previewLoader.loadFailed || thumbs.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 24))
                        .foregroundColor(.secondary.opacity(0.3))
                    Text("无法预览此 PDF")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(.vertical, showsIndicators: true) {
                    LazyVStack(spacing: 8) {
                        ForEach(Array(thumbs.enumerated()), id: \.offset) { idx, img in
                            pdfPageThumbView(img: img, pageNumber: idx + 1, total: pageCount)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                }
            }

            HStack {
                Text(fileName)
                    .font(.system(size: 9.5))
                    .foregroundColor(.secondary.opacity(0.35))
                    .lineLimit(1)
                Spacer()
                finderRevealButton(filePath: path, tintColor: item.type.tintColor)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
        }
        .frame(minHeight: 250, maxHeight: .infinity)
    }

    private func pdfPageThumbView(img: NSImage, pageNumber: Int, total: Int) -> some View {
        VStack(spacing: 2) {
            Image(nsImage: img)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 6))
        }
    }

    // MARK: - Preview Content — File Markdown

    private func fileMarkdownPreviewContent(filePath path: String, item: ClipboardItem,
                                            info: CachedFileInfo) -> some View {
        let fileName = info.fileName ?? (path as NSString).lastPathComponent
        let fileSize = info.fileSizeStr ?? ""
        let cached = previewLoader.fileContent
        let tooLarge = previewLoader.isTooLarge
        let failed = previewLoader.loadFailed

        return VStack(spacing: 0) {
            Spacer().frame(height: 6)

            if tooLarge {
                VStack(spacing: 8) {
                    Image(systemName: "doc.text.magnifyingglass")
                        .font(.system(size: 24))
                        .foregroundColor(.secondary.opacity(0.3))
                    Text("文件过大（超过 5 MB），不支持预览")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                    Text("可在 Finder 中打开查看")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary.opacity(0.5))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let content = cached {
                MarkdownPreviewView(markdown: content)
                    .frame(minHeight: 250, maxHeight: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            } else if failed {
                VStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 24))
                        .foregroundColor(.secondary.opacity(0.3))
                    Text("无法读取 Markdown 文件")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                loadingSkeleton
            }

            HStack(spacing: 6) {
                Text(fileName)
                    .font(.system(size: 9.5))
                    .foregroundColor(.secondary.opacity(0.5))
                    .lineLimit(1)
                if !fileSize.isEmpty {
                    Text("·")
                        .font(.system(size: 9.5))
                        .foregroundColor(.secondary.opacity(0.3))
                    Text(fileSize)
                        .font(.system(size: 9.5, design: .monospaced))
                        .foregroundColor(.secondary.opacity(0.4))
                }

                Spacer()

                finderRevealButton(filePath: path, tintColor: ClipboardContentType.markdown.tintColor)

                Button(action: {
                    let pasteboard = NSPasteboard.general
                    pasteboard.clearContents()
                    if let content = cached {
                        pasteboard.setString(content, forType: .string)
                    }
                }) {
                    HStack(spacing: 3) {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 9, weight: .medium))
                        Text("复制原文")
                            .font(.system(size: 9.5, weight: .medium))
                    }
                    .foregroundColor(Color(nsColor: ClipboardContentType.markdown.tintColor).opacity(0.7))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color(nsColor: ClipboardContentType.markdown.tintColor).opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 5))
                }
                .buttonStyle(.borderless)
                .focusable(false)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
        }
        .frame(minHeight: 250, maxHeight: .infinity)
    }

    // MARK: - Preview Content — File Text

    private func fileTextPreviewContent(filePath path: String, item: ClipboardItem,
                                         info: CachedFileInfo) -> some View {
        let fileName = info.fileName ?? (path as NSString).lastPathComponent
        let ext = info.ext ?? ""
        let isCodeExt: Set<String> = ["swift", "m", "mm", "kt", "kts", "java", "py", "js", "ts",
                                       "c", "cpp", "cc", "cxx", "cs", "h", "hpp",
                                       "go", "rs", "php", "rb", "sh", "bash", "zsh",
                                       "html", "css", "scss", "sql", "lua", "scala"]
        let isCode = isCodeExt.contains(ext)
        let fileSize = info.fileSizeStr ?? ""

        let cached = previewLoader.fileContent
        let tooLarge = previewLoader.isTooLarge
        let failed = previewLoader.loadFailed

        return VStack(spacing: 0) {
            HStack(spacing: 6) {
                TypeIconView(item: item, size: 10, opacity: 0.7)
                Text(fileName)
                    .font(.system(size: 10.5))
                    .foregroundColor(.primary.opacity(0.7))
                    .lineLimit(1)
                Spacer()
                if !fileSize.isEmpty {
                    Text(fileSize)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(.secondary.opacity(0.5))
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)

            Divider().opacity(0.1)

            if tooLarge {
                VStack(spacing: 8) {
                    Image(systemName: "doc.text.magnifyingglass")
                        .font(.system(size: 24))
                        .foregroundColor(.secondary.opacity(0.3))
                    Text("文件过大（超过 5 MB），不支持预览")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                    Text("可在 Finder 中打开查看")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary.opacity(0.5))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let content = cached {
                if isCode {
                    // Syntax-highlighted code preview — no truncation
                    Spacer().frame(height: 2)
                    CodeHighlightView(
                        code: content,
                        language: CodeHighlightView.languageForExtension(ext),
                        fontPointSize: 11.5
                    )
                    .frame(minHeight: 180, maxHeight: .infinity)
                } else {
                    let previewLimit = 10_000
                    let truncated = content.count > previewLimit
                    let displayText = truncated ? String(content.prefix(previewLimit)) : content
                    ScrollView(.vertical, showsIndicators: true) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(displayText)
                                .font(.system(size: 12.5))
                                .foregroundColor(.primary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .textSelection(.enabled)

                            if truncated {
                                Text("… 预览已截断（共 \(PreviewHelpers.formattedCount(content.count)) 字符）")
                                    .font(.system(size: 10))
                                    .foregroundColor(.secondary.opacity(0.5))
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                    }
                }
            } else if failed {
                VStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 24))
                        .foregroundColor(.secondary.opacity(0.3))
                    Text("无法读取文件内容")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            HStack(spacing: 6) {
                Text(path)
                    .font(.system(size: 9))
                    .foregroundColor(.secondary.opacity(0.3))
                    .lineLimit(1)

                Spacer()

                if isCode, let content = cached {
                    Button(action: {
                        let pasteboard = NSPasteboard.general
                        pasteboard.clearContents()
                        pasteboard.setString(content, forType: .string)
                    }) {
                        HStack(spacing: 3) {
                            Image(systemName: "doc.on.doc")
                                .font(.system(size: 9, weight: .medium))
                            Text("复制代码")
                                .font(.system(size: 9.5, weight: .medium))
                        }
                        .foregroundColor(Color(nsColor: item.type.tintColor).opacity(0.7))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color(nsColor: item.type.tintColor).opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 5))
                    }
                    .buttonStyle(.borderless)
                    .focusable(false)
                }

                finderRevealButton(filePath: path, tintColor: item.type.tintColor)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
        }
        .frame(minHeight: 250, maxHeight: .infinity)
    }

    // MARK: - Preview Content — File Metadata (non-previewable)

    private func fileMetadataContent(filePath path: String, item: ClipboardItem,
                                      info: CachedFileInfo) -> some View {
        let fileName = info.fileName ?? (path as NSString).lastPathComponent
        let fileSize = info.fileSizeStr ?? ""
        let isDir = info.isDir
        let modDateStr = info.modDateStr

        return VStack(spacing: 0) {
            Spacer(minLength: 0)
            VStack(spacing: 10) {
                Image(systemName: isDir ? "folder.fill" : "doc.fill")
                    .font(.system(size: 32))
                    .foregroundColor(Color(nsColor: item.type.tintColor).opacity(0.4))

                Text(fileName)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.primary.opacity(0.7))
                    .lineLimit(2)
                    .multilineTextAlignment(.center)

                VStack(spacing: 3) {
                    HStack(spacing: 4) {
                        Text(isDir ? "文件夹" : item.displayLabel)
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                        Text("·")
                            .foregroundColor(.secondary.opacity(0.3))
                        Text(fileSize)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(.secondary)
                    }
                    if let modStr = modDateStr {
                        Text(modStr)
                            .font(.system(size: 10))
                            .foregroundColor(.secondary.opacity(0.45))
                    }

                    Text("不支持预览此文件类型")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary.opacity(0.35))
                        .padding(.top, 4)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            HStack {
                Text(path)
                    .font(.system(size: 9))
                    .foregroundColor(.secondary.opacity(0.3))
                    .lineLimit(1)
                Spacer()
                finderRevealButton(filePath: path, tintColor: item.type.tintColor)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
        }
        .frame(minHeight: 250, maxHeight: .infinity)
    }

    // MARK: - Preview Content — Address (Map)

    private func addressPreviewContent(item: ClipboardItem) -> some View {
        ZStack(alignment: .bottomLeading) {
            if previewLoader.isGeocoding {
                VStack(spacing: 10) {
                    Spacer()
                    ProgressView()
                        .scaleEffect(0.8)
                        .opacity(0.6)
                    Text("正在定位地址…")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary.opacity(0.5))
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let placemark = previewLoader.geocodedPlacemark,
                      let location = placemark.location {
                AddressMapView(
                    address: item.content.trimmingCharacters(in: .whitespacesAndNewlines),
                    coordinate: location.coordinate,
                    placemark: placemark
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            } else if previewLoader.geocodeFailed {
                VStack(spacing: 8) {
                    Spacer()
                    Image(systemName: "mappin.slash")
                        .font(.system(size: 24, weight: .light))
                        .foregroundColor(.secondary.opacity(0.3))
                    Text("无法定位该地址")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary.opacity(0.45))
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            // Overlay: compact address info on top of map
            if let placemark = previewLoader.geocodedPlacemark {
                HStack(spacing: 6) {
                    Image(systemName: "mappin.and.ellipse")
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundColor(.white)
                    Text(placemark.compactAddress)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.white.opacity(0.9))
                        .lineLimit(1)
                    Spacer()
                    if let locality = placemark.locality {
                        Text(locality)
                            .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                            .foregroundColor(.white.opacity(0.7))
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(.ultraThinMaterial)
                        .opacity(0.85)
                )
                .padding(10)
            }
        }
    }

    // MARK: - Preview Content — URL (Web Page)

    private func urlPreviewContent(item: ClipboardItem) -> some View {
        let trimmed = item.content.trimmingCharacters(in: .whitespacesAndNewlines)
        let isValidURL = URL(string: trimmed) != nil
        let displayURL = trimmed.count > 80 ? String(trimmed.prefix(77)) + "…" : trimmed

        return VStack(spacing: 0) {
            // Web view
            if isValidURL {
                WebPreviewView(urlString: trimmed)
                    .frame(minHeight: 250, maxHeight: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            } else {
                // Fallback for invalid URLs
                VStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 24))
                        .foregroundColor(.secondary.opacity(0.3))
                    Text("无法解析此链接")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            // URL info bar
            HStack(spacing: 6) {
                Image(systemName: "link")
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundColor(Color(nsColor: ClipboardContentType.url.tintColor).opacity(0.7))

                if let title = webPreviewState.pageTitle {
                    Text(title)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.primary.opacity(0.7))
                        .lineLimit(1)
                }

                if webPreviewState.isFetchingMetadata {
                    ProgressView()
                        .scaleEffect(0.5)
                        .frame(width: 12, height: 12)
                }

                Spacer()

                // Open in browser button
                Button(action: {
                    if let url = URL(string: trimmed) {
                        NSWorkspace.shared.open(url)
                    }
                }) {
                    HStack(spacing: 3) {
                        Image(systemName: "safari")
                            .font(.system(size: 9, weight: .medium))
                        Text("在浏览器中打开")
                            .font(.system(size: 9.5, weight: .medium))
                    }
                    .foregroundColor(Color(nsColor: ClipboardContentType.url.tintColor).opacity(0.7))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color(nsColor: ClipboardContentType.url.tintColor).opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 5))
                }
                .buttonStyle(.borderless)
                .focusable(false)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)

            // Full URL display
            ScrollView(.horizontal, showsIndicators: false) {
                Text(displayURL)
                    .font(.system(size: 9.5, design: .monospaced))
                    .foregroundColor(.secondary.opacity(0.45))
                    .textSelection(.enabled)
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 6)
        }
    }

    // MARK: - Preview Content — Markdown

    private func markdownPreviewContent(item: ClipboardItem) -> some View {
        let fullText = item.content.trimmingCharacters(in: .whitespacesAndNewlines)
        let stats = PreviewHelpers.previewTextStats(for: fullText)

        return VStack(spacing: 0) {
            Spacer().frame(height: 6)

            MarkdownPreviewView(markdown: fullText)
                .frame(minHeight: 250, maxHeight: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 10))

            HStack(spacing: 6) {
                Text(stats)
                    .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                    .foregroundColor(.secondary.opacity(0.5))

                Spacer()

                Button(action: {
                    let pasteboard = NSPasteboard.general
                    pasteboard.clearContents()
                    pasteboard.setString(fullText, forType: .string)
                }) {
                    HStack(spacing: 3) {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 9, weight: .medium))
                        Text("复制原文")
                            .font(.system(size: 9.5, weight: .medium))
                    }
                    .foregroundColor(Color(nsColor: ClipboardContentType.markdown.tintColor).opacity(0.7))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color(nsColor: ClipboardContentType.markdown.tintColor).opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 5))
                }
                .buttonStyle(.borderless)
                .focusable(false)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
        }
    }

    // MARK: - Preview Content — Text / Code / URL

    private func textPreviewContent(item: ClipboardItem) -> some View {
        let isCode = item.type == .code || item.type == .swift || item.type == .ios || item.type == .android
        let fullText = item.content.trimmingCharacters(in: .whitespacesAndNewlines)

        return VStack(spacing: 0) {
            if isCode {
                // Syntax-highlighted code preview — no truncation
                Spacer().frame(height: 4)
                CodeHighlightView(
                    code: fullText,
                    language: CodeHighlightView.languageForType(item.type),
                    fontPointSize: 11.5
                )
                .frame(minHeight: 180, maxHeight: .infinity)
            } else {
                let previewLimit = 10_000
                let isTruncated = fullText.count > previewLimit
                let displayText = isTruncated ? String(fullText.prefix(previewLimit)) : fullText
                ScrollView(.vertical, showsIndicators: true) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(displayText)
                            .font(.system(size: 13))
                            .foregroundColor(.primary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)

                        if isTruncated {
                            Text("… 预览已截断（共 \(PreviewHelpers.formattedCount(fullText.count)) 字符）")
                                .font(.system(size: 10))
                                .foregroundColor(.secondary.opacity(0.5))
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                }
                .frame(maxHeight: .infinity)
            }

            HStack(spacing: 6) {
                Text(PreviewHelpers.previewTextStats(for: fullText))
                    .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                    .foregroundColor(.secondary.opacity(0.4))

                Spacer()

                if isCode {
                    Button(action: {
                        let pasteboard = NSPasteboard.general
                        pasteboard.clearContents()
                        pasteboard.setString(fullText, forType: .string)
                    }) {
                        HStack(spacing: 3) {
                            Image(systemName: "doc.on.doc")
                                .font(.system(size: 9, weight: .medium))
                            Text("复制代码")
                                .font(.system(size: 9.5, weight: .medium))
                        }
                        .foregroundColor(.blue.opacity(0.7))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.blue.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 5))
                    }
                    .buttonStyle(.borderless)
                    .focusable(false)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)

            // 联系人卡片嵌入预览底部
            contactActionCard(item: item)
        }
        .frame(minHeight: 250, maxHeight: .infinity)
    }

    // MARK: - Contact Action Card

    @ViewBuilder
    private func contactActionCard(item: ClipboardItem) -> some View {
        let detectionService = ContactDetectionService.shared

        // 当选中项文本包含姓名+电话时显示联系人操作卡片
        if detectionService.showContactPrompt,
           let contact = detectionService.detectedContact {
            VStack(alignment: .leading, spacing: 10) {
                Divider().opacity(0.15)

                HStack(spacing: 10) {
                    Image(systemName: "person.circle.fill")
                        .foregroundColor(.blue)
                        .font(.system(size: 20))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(contact.displayTitle)
                            .font(.system(size: 13, weight: .semibold))
                        if !contact.displaySubtitle.isEmpty {
                            Text(contact.displaySubtitle)
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                    }

                    Spacer()

                    // 保存状态指示
                    contactSaveStatusView(detectionService: detectionService)
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color(NSColor.controlBackgroundColor))
                )
            }
            .transition(.opacity.combined(with: .move(edge: .bottom)))
        }
    }

    /// 联系人保存按钮/状态指示器
    @ViewBuilder
    private func contactSaveStatusView(detectionService: ContactDetectionService) -> some View {
        switch detectionService.saveStatus {
        case .idle:
            Button(action: {
                withAnimation { detectionService.confirmCreateContact() }
            }) {
                Text("添加到通讯录")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.blue)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }
            .buttonStyle(.plain)

        case .saving:
            HStack(spacing: 8) {
                ProgressView()
                    .scaleEffect(0.7)
                Text("正在添加…")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.secondary)
                Spacer()
            }

        case .success(let message):
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(.green)
                    .font(.system(size: 16))
                Text(message)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.green.opacity(0.8))
                Spacer()
                Button(action: {
                    withAnimation { detectionService.ignoreContact() }
                }) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.secondary)
                        .font(.system(size: 14))
                }
                .buttonStyle(.borderless)
            }

        case .error(let message):
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.circle.fill")
                    .foregroundColor(.red)
                    .font(.system(size: 16))
                Text(message)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.red.opacity(0.8))
                    .lineLimit(2)
                Spacer()
                HStack(spacing: 8) {
                    Button(action: {
                        withAnimation { detectionService.ignoreContact() }
                    }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                            .font(.system(size: 14))
                    }
                    .buttonStyle(.borderless)
                    .help("忽略")

                    Button("重试") {
                        withAnimation { detectionService.confirmCreateContact() }
                    }
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.red)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .buttonStyle(.plain)
                    .help("重试")
                }
            }
        }
    }

    // MARK: - Finder Reveal Button

    /// Button that reveals a file in Finder, styled consistently with other preview action buttons.
    private func finderRevealButton(filePath: String, tintColor: NSColor) -> some View {
        Button(action: {
            NSWorkspace.shared.selectFile(filePath, inFileViewerRootedAtPath: "")
        }) {
            HStack(spacing: 3) {
                Image(systemName: "folder")
                    .font(.system(size: 9, weight: .medium))
                Text("在 Finder 中显示")
                    .font(.system(size: 9.5, weight: .medium))
            }
            .foregroundColor(Color(nsColor: tintColor).opacity(0.7))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color(nsColor: tintColor).opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 5))
        }
        .buttonStyle(.borderless)
        .focusable(false)
    }

    // MARK: - Card Scroll View

    private var cardScrollView: some View {
        ClipboardCollection(
            items: filteredItems,
            selectedIndex: safeSelectedIndex,
            onSelect: onSelect,
            onDelete: { deleteItem($0) },
            onShare: { shareItem($0) },
            onNavigate: { navState.selectedIndex = $0 }
        )
        .frame(height: 190)
    }

    // MARK: - Delete & Share

    private func deleteItem(_ item: ClipboardItem) {
        manager.deleteItem(item)
        if navState.selectedIndex >= filteredItems.count {
            navState.selectedIndex = max(0, filteredItems.count - 1)
        }
    }

    private func shareItem(_ item: ClipboardItem) {
        let shareItems = buildShareItems(for: item)
        guard !shareItems.isEmpty,
              let window = NSApp.keyWindow else { return }
        let picker = NSSharingServicePicker(items: shareItems)
        picker.show(relativeTo: .zero, of: window.contentView!, preferredEdge: .maxY)
    }

    private func buildShareItems(for item: ClipboardItem) -> [Any] {
        let trimmed = item.content.trimmingCharacters(in: .whitespacesAndNewlines)

        if item.type == .image, trimmed.hasPrefix("/"), FileManager.default.fileExists(atPath: trimmed) {
            return [URL(fileURLWithPath: trimmed)]
        }

        if let img = item.previewImage {
            return [img]
        }

        if trimmed.hasPrefix("/"), FileManager.default.fileExists(atPath: trimmed) {
            return [URL(fileURLWithPath: trimmed)]
        }

        if item.type == .url, let url = URL(string: item.content) {
            return [url]
        }

        return [item.content]
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(.ultraThinMaterial)
                    .frame(width: 58, height: 58)
                    .shadow(color: .black.opacity(0.04), radius: 4, x: 0, y: 2)
                Image(systemName: "clipboard")
                    .font(.system(size: 24, weight: .light))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color.secondary.opacity(0.35), Color.secondary.opacity(0.18)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            }
            VStack(spacing: 5) {
                Text("妙贴灵动板为空")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.secondary.opacity(0.55))
                Text("复制文字或图片后自动出现在这里")
                    .font(.system(size: 11.5))
                    .foregroundColor(.secondary.opacity(0.3))
            }
        }
    }

    // MARK: - Footer

    private var footerView: some View {
        HStack(spacing: 0) {
            statusIndicator

            Spacer()

            shortcutPill("← →", "导航")
            shortcutPill("↩", "粘贴")
            shortcutPill("Esc", "关闭")

            if !filteredItems.isEmpty {
                Text("\(safeSelectedIndex + 1)/\(filteredItems.count)")
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(.secondary.opacity(0.35))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(.ultraThinMaterial)
                    .clipShape(Capsule())
                    .padding(.leading, 10)
            }
        }
    }

    private var statusIndicator: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [Color.green, Color.green.opacity(0.6)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 6, height: 6)
                .shadow(color: .green.opacity(0.4), radius: 3)
            Text("\(manager.items.count) 条记录")
                .font(.system(size: 10.5, weight: .medium))
                .foregroundColor(.secondary.opacity(0.45))
        }
    }

    private func shortcutPill(_ key: String, _ label: String) -> some View {
        HStack(spacing: 4) {
            Text(key)
                .font(.system(size: 10, weight: .medium, design: .monospaced))
            Text(label)
                .font(.system(size: 10, weight: .regular))
        }
        .foregroundColor(.secondary.opacity(0.35))
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
    }
}

// MARK: - Clear Video Player (macOS)

private struct ClearVideoPlayer: NSViewRepresentable {
    let url: URL
    private let player: AVPlayer

    init(url: URL) {
        self.url = url
        self.player = AVPlayer(url: url)
    }

    func makeNSView(context: Context) -> AVPlayerView {
        let view = AVPlayerView()
        view.player = player
        view.controlsStyle = .inline
        view.showsFrameSteppingButtons = false
        view.showsSharingServiceButton = false
        view.allowsVideoFrameAnalysis = false

        // Remove black background from the video layer
        view.wantsLayer = true
        view.layer?.backgroundColor = .clear

        // Also clear sublayer backgrounds
        if let videoLayer = view.layer?.sublayers?.first {
            videoLayer.backgroundColor = .clear
        }

        return view
    }

    func updateNSView(_ nsView: AVPlayerView, context: Context) {
        if nsView.player != player {
            nsView.player = player
            // Re-clear sublayer backgrounds on update
            nsView.layer?.backgroundColor = .clear
            if let videoLayer = nsView.layer?.sublayers?.first {
                videoLayer.backgroundColor = .clear
            }
        }
    }

    static func dismantleNSView(_ nsView: AVPlayerView, coordinator: Coordinator) {
        nsView.player?.pause()
        nsView.player = nil
    }
}
