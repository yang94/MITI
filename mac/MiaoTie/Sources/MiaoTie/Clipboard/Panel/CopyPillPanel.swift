import AppKit
import SwiftUI

// MARK: - Copy Pill Panel

/// A Dynamic Island–style floating pill that appears when the user copies content.
/// Features fluid spring animations, content morphing, and hover micro-interactions
/// that mimic the iOS Dynamic Island interaction model.
final class CopyPillPanel: NSPanel {

    // MARK: - Constants

    private static let pillWidth: CGFloat = 200
    private static let pillHeight: CGFloat = 36
    private static let autoDismissInterval: TimeInterval = 3.5

    /// Horizontal padding so scale animations don't clip at window edges.
    private static let scalePadH: CGFloat = 18
    private static var windowWidth: CGFloat  { pillWidth  + scalePadH * 2 }
    private static var windowHeight: CGFloat { pillHeight }

    // Quick appear: pop up fast
    private static let appearDuration: CFTimeInterval = 0.18

    // Hover — quick micro-interaction with snappy response
    private static let hoverStiffness: CGFloat       = 360
    private static let hoverDamping: CGFloat         = 28
    private static let hoverMass: CGFloat            = 0.4

    // Tap dismiss — crisp pop with controlled bounce
    private static let tapStiffness: CGFloat         = 500
    private static let tapDamping: CGFloat           = 22
    private static let tapMass: CGFloat              = 0.4

    // MARK: - State

    private var dismissTimer: Timer?
    private var isHovering = false
    /// Tracks the current pill content for animation-aware updates.
    private var currentItem: ClipboardItem?

    /// Reused across shows to avoid SwiftUI view-construction overhead.
    private var pillWrapper: NSView?
    private var hostingView: NSHostingView<PillContentView>?

    var onTap: (() -> Void)?

    // MARK: - Init

    init(onTap: (() -> Void)? = nil) {
        self.onTap = onTap

        let w = Self.windowWidth
        let h = Self.windowHeight

        guard let screen = Self.currentMouseScreen() else {
            super.init(
                contentRect: NSRect(x: 0, y: 0, width: w, height: h),
                styleMask: [.borderless],
                backing: .buffered,
                defer: false
            )
            return
        }

        let vf = screen.visibleFrame
        let x = vf.midX - Self.pillWidth / 2 - Self.scalePadH
        // NSWindow origin is bottom-left; anchor pill top to screen top
        let y = vf.maxY - h

        super.init(
            contentRect: NSRect(x: x, y: y, width: w, height: h),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )

        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false          // shadow handled inside SwiftUI pillBackground
        ignoresMouseEvents = false
        animationBehavior = .none
        hidesOnDeactivate = false

        // Padded container — the visual pill is centered inside, with extra
        // breathing room so scale animations (hover 1.04×, appear 0.65→1.0)
        // never clip against the window bounds.
        let container = NSView(frame: NSRect(x: 0, y: 0, width: w, height: h))
        container.wantsLayer = true
        container.layer?.backgroundColor = NSColor.clear.cgColor
        contentView = container

        // Pill's own layer handles all transforms; container stays at identity.
    }

    // MARK: - Public API

    /// Show the pill with copied item information.
    /// Wrapper (pillWrapper) is created once and reused. HostingView is fresh
    /// for first-build and re-show after dismiss; only swapped in-place when
    /// the pill is already visible.
    func show(with item: ClipboardItem) {
        dismissTimer?.invalidate()

        let displayText = displayTextForItem(item)

        // Left: app icon (with SF Symbol fallback); Right: type badge
        let appIcon: NSImage? = {
            if let bundleID = item.sourceBundleID {
                return SourceAppIconCache.shared.icon(for: bundleID)
            }
            return nil
        }()
        let fallbackIcon = item.type.sfSymbol
        let iconColor = Color(item.type.tintColor)
        let typeIcon = item.type.sfSymbol
        let typeColor = Color(item.type.tintColor)
        let typeBrandImage = item.type.brandImage

        guard let container = contentView else { return }

        let pillFrame = NSRect(x: Self.scalePadH, y: 0,
                                width: Self.pillWidth, height: Self.pillHeight)

        let isFirstBuild = pillWrapper == nil

        if isFirstBuild {
            // ── One-time view construction ──
            let wrapper = NSView(frame: pillFrame)
            wrapper.wantsLayer = true
            wrapper.layer?.backgroundColor = NSColor(white: 0.17, alpha: 0.92).cgColor
            wrapper.layer?.cornerRadius = Self.pillHeight / 2
            wrapper.layer?.masksToBounds = true
            wrapper.layer?.borderColor = NSColor.white.withAlphaComponent(0.12).cgColor
            wrapper.layer?.borderWidth = 0.5

            let hosting = NSHostingView(rootView: PillContentView(
                appIcon: appIcon, fallbackIcon: fallbackIcon,
                iconColor: iconColor, text: displayText,
                typeIcon: typeIcon, typeColor: typeColor,
                typeBrandImage: typeBrandImage
            ))
            hosting.wantsLayer = true
            hosting.layer?.backgroundColor = NSColor.clear.cgColor
            hosting.frame = NSRect(x: 0, y: 0, width: Self.pillWidth, height: Self.pillHeight)

            wrapper.addSubview(hosting)
            container.subviews.forEach { $0.removeFromSuperview() }
            container.addSubview(wrapper)

            pillWrapper = wrapper
            hostingView = hosting

            animateAppearance(wrapper: wrapper)
        } else if isVisible {
            // Visible → swap content.
            hostingView?.rootView = PillContentView(
                appIcon: appIcon, fallbackIcon: fallbackIcon,
                iconColor: iconColor, text: displayText,
                typeIcon: typeIcon, typeColor: typeColor,
                typeBrandImage: typeBrandImage
            )
            hostingView?.layout()
        } else {
            // Re-show after auto-dismiss.
            // Old hostingView was purged on dismiss — create a fresh one with
            // new content. No old pixels exist, so nothing can flash.
            guard let wrapper = pillWrapper else { return }
            let hosting = NSHostingView(rootView: PillContentView(
                appIcon: appIcon, fallbackIcon: fallbackIcon,
                iconColor: iconColor, text: displayText,
                typeIcon: typeIcon, typeColor: typeColor,
                typeBrandImage: typeBrandImage
            ))
            hosting.wantsLayer = true
            hosting.layer?.backgroundColor = NSColor.clear.cgColor
            hosting.frame = NSRect(x: 0, y: 0, width: Self.pillWidth, height: Self.pillHeight)
            wrapper.addSubview(hosting)
            hostingView = hosting
            hosting.layout()
            animateAppearance(wrapper: wrapper)
        }

        // Tracking area covers the visual pill area only
        container.trackingAreas.forEach { container.removeTrackingArea($0) }
        let ta = NSTrackingArea(
            rect: pillFrame,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        container.addTrackingArea(ta)

        repositionToTopCenter()
        currentItem = item
        scheduleAutoDismiss()
    }

    /// Dismiss the pill with optional animation.
    func dismiss(animated: Bool = true) {
        dismissTimer?.invalidate()
        dismissTimer = nil
        currentItem = nil

        guard animated else {
            orderOut(nil)
            alphaValue = 1
            resetLayerTransform()
            return
        }

        animateDisappearance()
    }

    /// Called when user clicks the pill — snap-close then open panel.
    private func handleTap() {
        dismissTimer?.invalidate()
        dismissTimer = nil

        // Quick dismiss with a satisfying micro-bounce
        animateTapDismiss { [weak self] in
            self?.resetLayerTransform()
            self?.onTap?()
        }
    }

    // MARK: - Mouse Events

    /// Entire window acts as a click target — tap anywhere to trigger.
    override func mouseDown(with event: NSEvent) {
        super.mouseDown(with: event)
        handleTap()
    }

    // MARK: - Hover Tracking

    override func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        guard !isHovering else { return }
        isHovering = true
        dismissTimer?.invalidate()

        // Subtle grow on hover
        animateHover(entered: true)
    }

    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        guard isHovering else { return }
        isHovering = false
        scheduleAutoDismiss()

        // Shrink back to normal
        animateHover(entered: false)
    }

    // MARK: - Animation Engines

    /// Quick pop-in: short scale + fade, no complex anchor point dance.
    private func animateAppearance(wrapper: NSView) {
        wrapper.wantsLayer = true
        guard let layer = wrapper.layer else { return }

        // Set layer invisible BEFORE showing window — prevents any flash of old content.
        // CATransaction.commit() only commits the transaction; we need flush() to
        // push changes to the render server synchronously, before makeKeyAndOrderFront.
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.transform = CATransform3DMakeScale(0.88, 0.88, 1)
        layer.opacity = 0
        CATransaction.commit()
        CATransaction.flush()

        // Now show the window — render server already knows about opacity=0
        alphaValue = 0
        makeKeyAndOrderFront(nil)
        contentView?.layoutSubtreeIfNeeded()

        let dur = Self.appearDuration

        let sx = CASpringAnimation(keyPath: "transform.scale.x")
        sx.fromValue = 0.88; sx.toValue = 1.0
        sx.stiffness = 350; sx.damping = 20; sx.mass = 0.6
        sx.initialVelocity = 0.5
        sx.fillMode = .forwards; sx.isRemovedOnCompletion = false

        let sy = CASpringAnimation(keyPath: "transform.scale.y")
        sy.fromValue = 0.88; sy.toValue = 1.0
        sy.stiffness = 350; sy.damping = 20; sy.mass = 0.6
        sy.initialVelocity = 0.5
        sy.fillMode = .forwards; sy.isRemovedOnCompletion = false

        layer.add(sx, forKey: "pillAppearScaleX")
        layer.add(sy, forKey: "pillAppearScaleY")

        let fadeIn = CABasicAnimation(keyPath: "opacity")
        fadeIn.fromValue = 0; fadeIn.toValue = 1
        fadeIn.duration = dur * 0.6
        fadeIn.fillMode = .forwards; fadeIn.isRemovedOnCompletion = false
        layer.add(fadeIn, forKey: "pillAppearFade")

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.transform = CATransform3DIdentity
        layer.opacity = 1
        CATransaction.commit()

        alphaValue = 1.0

        DispatchQueue.main.asyncAfter(deadline: .now() + dur) { [weak self] in
            self?.resetLayerTransform()
        }
    }

    /// Quick shrink out: mirror of appear.
    private func animateDisappearance() {
        guard let wrapper = pillWrapper else {
            orderOut(nil)
            return
        }
        wrapper.wantsLayer = true
        guard let layer = wrapper.layer else {
            orderOut(nil)
            return
        }

        let dur = Self.appearDuration

        // Scale down
        let sx = CASpringAnimation(keyPath: "transform.scale.x")
        sx.fromValue = 1.0; sx.toValue = 0.88
        sx.stiffness = 350; sx.damping = 20; sx.mass = 0.6
        sx.initialVelocity = 0
        sx.fillMode = .forwards; sx.isRemovedOnCompletion = false

        let sy = CASpringAnimation(keyPath: "transform.scale.y")
        sy.fromValue = 1.0; sy.toValue = 0.88
        sy.stiffness = 350; sy.damping = 20; sy.mass = 0.6
        sy.initialVelocity = 0
        sy.fillMode = .forwards; sy.isRemovedOnCompletion = false

        layer.add(sx, forKey: "pillDismissScaleX")
        layer.add(sy, forKey: "pillDismissScaleY")

        let fadeOut = CABasicAnimation(keyPath: "opacity")
        fadeOut.fromValue = 1; fadeOut.toValue = 0
        fadeOut.duration = dur * 0.6
        fadeOut.fillMode = .forwards; fadeOut.isRemovedOnCompletion = false
        layer.add(fadeOut, forKey: "pillDismissFade")

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.transform = CATransform3DMakeScale(0.88, 0.88, 1)
        layer.opacity = 0
        CATransaction.commit()

        DispatchQueue.main.asyncAfter(deadline: .now() + dur) { [weak self] in
            guard let self else { return }
            self.orderOut(nil)
            self.alphaValue = 1
            self.resetLayerTransform()
            // Purge old rendered content so next show gets a clean slate
            self.hostingView?.removeFromSuperview()
            self.hostingView = nil
        }
    }

    /// Snappy tap dismissal — the pill "pops" with a micro-bounce, exactly like
    /// tapping an active Dynamic Island notification. Very fast decay, satisfying feel.
    private func animateTapDismiss(completion: @escaping () -> Void) {
        guard let wrapper = pillWrapper else {
            orderOut(nil)
            completion()
            return
        }
        wrapper.wantsLayer = true
        guard let layer = wrapper.layer else {
            orderOut(nil)
            completion()
            return
        }

        // ── Pop: scale 1.0 → 0.9 with high stiffness spring ──
        let sx = CASpringAnimation(keyPath: "transform.scale.x")
        sx.fromValue = 1.0
        sx.toValue   = 0.9
        sx.stiffness = Self.tapStiffness
        sx.damping   = Self.tapDamping
        sx.mass      = Self.tapMass
        sx.initialVelocity = -2.0 // negative = accelerate into shrink
        sx.duration  = sx.settlingDuration
        sx.fillMode  = .forwards
        sx.isRemovedOnCompletion = false

        let sy = CASpringAnimation(keyPath: "transform.scale.y")
        sy.fromValue = 1.0
        sy.toValue   = 0.92
        sy.stiffness = Self.tapStiffness
        sy.damping   = Self.tapDamping
        sy.mass      = Self.tapMass
        sy.initialVelocity = -2.0
        sy.duration  = sy.settlingDuration
        sy.fillMode  = .forwards
        sy.isRemovedOnCompletion = false

        layer.add(sx, forKey: "pillTapScaleX")
        layer.add(sy, forKey: "pillTapScaleY")

        // ── Fade out, synced to the pop ──
        let tapDuration = sx.settlingDuration
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = tapDuration * 0.4
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            animator().alphaValue = 0
        } completionHandler: {
            self.orderOut(nil)
            self.alphaValue = 1
            self.resetLayerTransform()
            self.hostingView?.removeFromSuperview()
            self.hostingView = nil
            completion()
        }
    }

    /// Subtle scale + shadow shift on hover — lighter, faster micro-interaction.
    /// Apple's Dynamic Island hover: barely perceptible 1.04× grow with no shadow change,
    /// keeping the pill feeling solid and anchored.
    private func animateHover(entered: Bool) {
        guard let wrapper = pillWrapper else { return }
        wrapper.wantsLayer = true
        guard let layer = wrapper.layer else { return }

        let scale: CGFloat = entered ? 1.04 : 1.0

        // Asymmetric hover — X grows slightly more than Y for a "pill-plump" feel
        let sx = CASpringAnimation(keyPath: "transform.scale.x")
        sx.fromValue = entered ? 1.0 : 1.04
        sx.toValue   = scale
        sx.stiffness = Self.hoverStiffness
        sx.damping   = Self.hoverDamping
        sx.mass      = Self.hoverMass
        sx.initialVelocity = 0.3
        sx.duration  = sx.settlingDuration
        sx.fillMode  = .forwards
        sx.isRemovedOnCompletion = false

        let sy = CASpringAnimation(keyPath: "transform.scale.y")
        sy.fromValue = entered ? 1.0 : 1.03
        sy.toValue   = entered ? 1.03 : 1.0
        sy.stiffness = Self.hoverStiffness
        sy.damping   = Self.hoverDamping
        sy.mass      = Self.hoverMass
        sy.initialVelocity = 0.3
        sy.duration  = sy.settlingDuration
        sy.fillMode  = .forwards
        sy.isRemovedOnCompletion = false

        layer.add(sx, forKey: "pillHoverScaleX")
        layer.add(sy, forKey: "pillHoverScaleY")
        layer.transform = CATransform3DMakeScale(
            scale, entered ? 1.03 : 1.0, 1
        )
    }

    // MARK: - Helpers

    private func resetLayerTransform() {
        guard let wrapper = pillWrapper else { return }
        wrapper.wantsLayer = true
        guard let layer = wrapper.layer else { return }
        layer.removeAllAnimations()
        // Use frame (superview coords) — bounds.midX is always relative to (0,0)
        let f = wrapper.frame
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.transform = CATransform3DIdentity
        layer.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        layer.position = CGPoint(x: f.midX, y: f.midY)
        layer.opacity = 1
        CATransaction.commit()
    }

    private func scheduleAutoDismiss() {
        dismissTimer?.invalidate()
        dismissTimer = Timer.scheduledTimer(
            withTimeInterval: Self.autoDismissInterval,
            repeats: false
        ) { [weak self] _ in
            self?.dismiss()
        }
    }

    /// Returns the screen where the mouse cursor currently resides.
    private static func currentMouseScreen() -> NSScreen? {
        let mouseLoc = NSEvent.mouseLocation
        return NSScreen.screens.first { $0.frame.contains(mouseLoc) } ?? NSScreen.main
    }

    private func repositionToTopCenter() {
        guard let screen = Self.currentMouseScreen() else { return }
        let vf = screen.visibleFrame
        // NSWindow origin is bottom-left — pill top flush with screen top
        let x = vf.midX - Self.pillWidth / 2 - Self.scalePadH
        let y = vf.maxY - Self.windowHeight
        setFrame(NSRect(x: x, y: y, width: Self.windowWidth, height: Self.windowHeight), display: false)
    }

    private func displayTextForItem(_ item: ClipboardItem) -> String {
        if item.imageData != nil {
            return "已复制图片"
        }
        // File: show just the name — type badge handles classification on the right
        if item.content.hasPrefix("/") && FileManager.default.fileExists(atPath: item.content) {
            return (item.content as NSString).lastPathComponent
        }
        let trimmed = item.content
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
        if trimmed.count > 28 {
            return String(trimmed.prefix(25)) + "…"
        }
        return trimmed
    }
}

// MARK: - Pill Content View

struct PillContentView: View {
    let appIcon: NSImage?
    let fallbackIcon: String
    let iconColor: Color
    let text: String
    var typeIcon: String? = nil
    var typeColor: Color? = nil
    var typeBrandImage: NSImage? = nil

    var body: some View {
        HStack(spacing: 4) {
            if let nsImage = appIcon {
                Image(nsImage: nsImage)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 14, height: 14)
            } else {
                Image(systemName: fallbackIcon)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(iconColor)
                    .frame(width: 14, height: 14)
            }

            Text(text)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.white.opacity(0.9))
                .lineLimit(1)
                .truncationMode(.tail)

            Spacer(minLength: 0)

            if let brandImg = typeBrandImage {
                Image(nsImage: brandImg)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 14, height: 12)
            } else if let icon = typeIcon, let color = typeColor {
                Image(systemName: icon)
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(color)
                    .frame(width: 14, height: 12)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
    }
}
