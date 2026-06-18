import AppKit
import Darwin

// MARK: - Bypass macOS 15+ SDK obsoletion
// These symbols exist at runtime on macOS 14 (our min target).
// @_silgen_name avoids the compiler-level availability error.

@_silgen_name("CGDisplayCreateImage")
private func _cgDisplayCreateImage(_ displayID: UInt32) -> CGImage?

@_silgen_name("CGWindowListCreateImage")
private func _cgWindowListCreateImage(
    _ screenBounds: CGRect,
    _ listOption: UInt32,
    _ windowID: UInt32,
    _ imageOption: UInt32
) -> CGImage?

// MARK: - Screenshot Capture Mode

enum ScreenshotCaptureMode {
    case area
    case window
    case full
}

// MARK: - Capture Result

enum ScreenshotCaptureResult {
    case success(NSImage)
    case cancelled
    case failed
}

// MARK: - Overlay Controller

/// Manages full-screen overlay for interactive screenshot capture.
/// Self-retains until capture completes. Non-blocking.
final class ScreenshotOverlayController: NSObject {

    var onCapture: ((ScreenshotCaptureResult) -> Void)?

    private var overlayWindows: [NSWindow] = []
    private var mode: ScreenshotCaptureMode = .area
    private var screenSnapshot: NSImage?
    private var selfRetain: ScreenshotOverlayController?
    private var cursorPushed = false

    deinit {
        print("[Screenshot] OverlayController deinit")
    }

    // MARK: - Start

    func startCapture(mode: ScreenshotCaptureMode) {
        selfRetain = self
        self.mode = mode

        if mode == .full {
            let img = captureAllScreens()
            print("[Screenshot] Full capture: \(img != nil ? "OK \(img!.size)" : "FAILED")")
            onCapture?(img != nil ? .success(img!) : .failed)
            cleanup()
            return
        }

        // Take snapshot now before overlay covers the screen
        screenSnapshot = captureAllScreens()
        print("[Screenshot] Pre-snapshot: \(screenSnapshot != nil ? "OK \(screenSnapshot!.size)" : "FAILED")")

        // Show overlay on every screen
        for screen in NSScreen.screens {
            let win = makeOverlayWindow(screen: screen, mode: mode)
            overlayWindows.append(win)
        }
        print("[Screenshot] Showing \(overlayWindows.count) overlay window(s)")
    }

    // MARK: - Screen Capture

    /// Snapshot all active displays into one composite NSImage.
    private func captureAllScreens() -> NSImage? {
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else { return nil }

        let ids = UnsafeMutablePointer<CGDirectDisplayID>.allocate(capacity: Int(count))
        defer { ids.deallocate() }
        guard CGGetActiveDisplayList(count, ids, &count) == .success, count > 0 else { return nil }
        let displayIDs = Array(UnsafeBufferPointer(start: ids, count: Int(count)))

        // Collect bounds
        let boundsList = displayIDs.map { CGDisplayBounds($0) }
        var union = CGRect.null
        for b in boundsList { union = union.union(b) }

        // Single display fast path
        if displayIDs.count == 1 {
            guard let cg = _cgDisplayCreateImage(displayIDs[0]) else { return nil }
            return NSImage(cgImage: cg, size: boundsList[0].size)
        }

        // Multi-display composite
        let comp = NSImage(size: union.size)
        comp.lockFocus()
        for (i, did) in displayIDs.enumerated() {
            guard let cg = _cgDisplayCreateImage(did) else { continue }
            let b = boundsList[i]
            let img = NSImage(cgImage: cg, size: b.size)
            img.draw(in: CGRect(x: b.minX - union.minX,
                                y: b.minY - union.minY,
                                width: b.width,
                                height: b.height),
                     from: .zero, operation: .copy, fraction: 1)
        }
        comp.unlockFocus()
        return comp
    }

    /// Global bounding rect across all screens (for coordinate conversions).
    private var screensUnion: CGRect {
        var u = CGRect.null
        for s in NSScreen.screens { u = u.union(s.frame) }
        return u.isNull ? CGRect(origin: .zero, size: .zero) : u
    }

    /// Look up display ID from an NSScreen (used for overlay creation only).
    private func screenDisplayID(_ screen: NSScreen) -> CGDirectDisplayID? {
        screen.deviceDescription[.init("NSScreenNumber")] as? CGDirectDisplayID
    }

    // MARK: - Overlay Window

    private func makeOverlayWindow(screen: NSScreen, mode: ScreenshotCaptureMode) -> NSWindow {
        let frame = screen.frame

        let overlayView = SimpleOverlayView(frame: NSRect(origin: .zero, size: frame.size))
        overlayView.mode = mode
        overlayView.onFinish = { [weak self] rect in
            self?.handleSelection(rect)
        }
        overlayView.onCancel = { [weak self] in
            self?.handleCancel()
        }
        overlayView.onWindowSelect = { [weak self] point in
            self?.handleWindowSelect(point)
        }

        let win = NSWindow(contentRect: frame,
                           styleMask: .borderless,
                           backing: .buffered,
                           defer: false,
                           screen: screen)
        win.isOpaque = false
        win.backgroundColor = .clear
        win.level = .screenSaver
        win.collectionBehavior = [.canJoinAllSpaces, .ignoresCycle, .fullScreenAuxiliary]
        win.ignoresMouseEvents = false
        win.contentView = overlayView
        win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        if !cursorPushed {
            NSCursor.crosshair.push()
            cursorPushed = true
        }

        return win
    }

    // MARK: - Handlers

    /// All handlers defer to next run-loop tick so the source event
    /// (mouseUp / keyDown / mouseDown) can fully return before we
    /// close & destroy the overlay window.
    private func handleSelection(_ rect: CGRect) {
        print("[Screenshot] Selection: \(rect)")
        let result: ScreenshotCaptureResult
        if let snap = screenSnapshot {
            let cropped = crop(snap, to: rect)
            print("[Screenshot] Cropped: \(cropped != nil ? "OK \(cropped!.size)" : "nil")")
            result = cropped != nil ? .success(cropped!) : .failed
        } else {
            print("[Screenshot] No snapshot, fallback")
            let fallback = captureAreaFallback(rect)
            result = fallback != nil ? .success(fallback!) : .failed
        }
        DispatchQueue.main.async { [weak self] in
            self?.onCapture?(result)
            self?.cleanup()
        }
    }

    private func handleCancel() {
        print("[Screenshot] Cancelled")
        DispatchQueue.main.async { [weak self] in
            self?.onCapture?(.cancelled)
            self?.cleanup()
        }
    }

    private func handleWindowSelect(_ point: CGPoint) {
        print("[Screenshot] Window select at: \(point)")
        guard let info = findWindow(at: point) else {
            print("[Screenshot] No window at point")
            DispatchQueue.main.async { [weak self] in
                self?.onCapture?(.failed)
                self?.cleanup()
            }
            return
        }
        print("[Screenshot] Found window: id=\(info.id) bounds=\(info.bounds)")
        // Cleanup overlay first, then capture the window
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.cleanup()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
                guard let self = self else { return }
                let cg = _cgWindowListCreateImage(
                    .null,
                    CGWindowListOption.optionIncludingWindow.rawValue,
                    info.id,
                    CGWindowImageOption.boundsIgnoreFraming.rawValue | CGWindowImageOption.bestResolution.rawValue
                )
                if let cg = cg {
                    self.onCapture?(.success(NSImage(cgImage: cg, size: info.bounds.size)))
                } else {
                    self.onCapture?(.failed)
                }
                // Already cleaned up above; just nil selfRetain for safety
                self.selfRetain = nil
            }
        }
    }

    // MARK: - Crop

    private func crop(_ image: NSImage, to rect: CGRect) -> NSImage? {
        guard rect.width > 10, rect.height > 10 else { return nil }

        let union = screensUnion
        guard !union.isNull, union.width > 0, union.height > 0 else { return nil }

        let out = NSImage(size: rect.size)
        out.lockFocus()
        image.draw(in: NSRect(origin: .zero, size: rect.size),
                   from: NSRect(x: rect.minX - union.minX, y: rect.minY - union.minY,
                                width: rect.width, height: rect.height),
                   operation: .copy, fraction: 1)
        out.unlockFocus()
        return out
    }

    /// Fallback: capture the selected area directly (bypasses pre-snapshot)
    private func captureAreaFallback(_ rect: CGRect) -> NSImage? {
        guard rect.width > 10, rect.height > 10 else { return nil }
        guard let cg = _cgWindowListCreateImage(
            rect,
            CGWindowListOption.optionOnScreenBelowWindow.rawValue,
            UInt32(kCGNullWindowID),
            CGWindowImageOption.bestResolution.rawValue
        ) else { return nil }
        return NSImage(cgImage: cg, size: rect.size)
    }

    // MARK: - Window Detection

    private func findWindow(at point: CGPoint) -> (id: CGWindowID, bounds: CGRect)? {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID)
                as? [[String: Any]] else { return nil }

        let sorted = list.sorted {
            ($0[kCGWindowLayer as String] as? Int ?? 0) > ($1[kCGWindowLayer as String] as? Int ?? 0)
        }

        for w in sorted {
            guard let b = w[kCGWindowBounds as String] as? [String: CGFloat],
                  let wid = w[kCGWindowNumber as String] as? Int,
                  let layer = w[kCGWindowLayer as String] as? Int,
                  let owner = w[kCGWindowOwnerName as String] as? String else { continue }

            if layer < 0 { continue }
            if ["Dock", "Window Server", "SystemUIServer"].contains(owner) { continue }
            if owner == Bundle.main.bundleIdentifier { continue }
            if owner.hasPrefix("com.apple.notification") { continue }

            let rect = CGRect(x: b["X"] ?? 0, y: b["Y"] ?? 0,
                              width: b["Width"] ?? 0, height: b["Height"] ?? 0)
            if rect.contains(point) {
                return (CGWindowID(wid), rect)
            }
        }
        return nil
    }

    // MARK: - Cleanup

    private func cleanup() {
        if cursorPushed {
            NSCursor.crosshair.pop()
            cursorPushed = false
        }
        for w in overlayWindows {
            w.orderOut(nil)
            w.close()
        }
        overlayWindows.removeAll()
        screenSnapshot = nil
        selfRetain = nil
    }
}

// MARK: - Simple Overlay View (CALayer-based, more reliable)

final class SimpleOverlayView: NSView {

    var mode: ScreenshotCaptureMode = .area
    var onFinish: ((CGRect) -> Void)?
    var onCancel: (() -> Void)?
    var onWindowSelect: ((CGPoint) -> Void)?

    private var startPt: NSPoint = .zero
    private var curPt: NSPoint = .zero
    private var dragging = false
    private var moved = false

    // Selection shape layer
    private let selLayer = CAShapeLayer()
    private let infoLayer = CATextLayer()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true

        // Background
        layer?.backgroundColor = NSColor.black.withAlphaComponent(0.4).cgColor

        // Selection layer
        selLayer.fillColor = NSColor.clear.cgColor
        selLayer.strokeColor = NSColor.white.cgColor
        selLayer.lineWidth = 1.5
        selLayer.lineDashPattern = [6, 4]
        selLayer.isHidden = true
        layer?.addSublayer(selLayer)

        // Info text
        infoLayer.fontSize = 11
        infoLayer.foregroundColor = NSColor.white.cgColor
        infoLayer.backgroundColor = NSColor.black.withAlphaComponent(0.6).cgColor
        infoLayer.cornerRadius = 4
        infoLayer.contentsScale = NSScreen.main?.backingScaleFactor ?? 2
        infoLayer.isHidden = true
        infoLayer.alignmentMode = .center
        layer?.addSublayer(infoLayer)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        window?.makeFirstResponder(self)
    }

    override var acceptsFirstResponder: Bool { true }

    // MARK: - Mouse

    override func mouseDown(with event: NSEvent) {
        if mode == .window {
            onWindowSelect?(event.locationInWindow)
            return
        }

        startPt = convert(event.locationInWindow, from: nil)
        curPt = startPt
        dragging = true
        moved = false
        updateSelectionLayer()
    }

    override func mouseDragged(with event: NSEvent) {
        guard dragging else { return }
        curPt = convert(event.locationInWindow, from: nil)
        if hypot(curPt.x - startPt.x, curPt.y - startPt.y) > 3 { moved = true }
        updateSelectionLayer()
    }

    override func mouseUp(with event: NSEvent) {
        guard dragging else { return }
        dragging = false

        if moved {
            let origin = window?.frame.origin ?? .zero
            let rect = CGRect(
                x: min(startPt.x, curPt.x) + origin.x,
                y: min(startPt.y, curPt.y) + origin.y,
                width: abs(curPt.x - startPt.x),
                height: abs(curPt.y - startPt.y)
            )
            onFinish?(rect)
        } else {
            onCancel?()
        }
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { onCancel?() } // ESC
    }

    // MARK: - Layer Update

    private func updateSelectionLayer() {
        let x = min(startPt.x, curPt.x)
        let y = min(startPt.y, curPt.y)
        let w = abs(curPt.x - startPt.x)
        let h = abs(curPt.y - startPt.y)

        guard w > 0, h > 0 else {
            selLayer.isHidden = true
            infoLayer.isHidden = true
            return
        }

        let rect = CGRect(x: x, y: y, width: w, height: h)
        selLayer.isHidden = false
        selLayer.path = CGPath(rect: rect, transform: nil)

        // Info text
        let text = "\(Int(w)) × \(Int(h))"
        infoLayer.string = text
        infoLayer.isHidden = false

        let textW = CGFloat(text.count) * 7 + 20
        let textH: CGFloat = 20
        let textY = min(y + h + 6, bounds.height - textH - 4)
        infoLayer.frame = CGRect(x: x, y: textY, width: max(textW, 50), height: textH)
    }
}
