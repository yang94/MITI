import AppKit
import SwiftUI

// MARK: - Scroll Notification

extension Notification.Name {
    /// Posted whenever the card strip scrolls (wheel or pan), so hovered cards can reset.
    static let miaoTieCardStripDidScroll = Notification.Name("MiaoTie.CardStripDidScroll")
}

// MARK: - Card Cell Identifier

let cardCellID = NSUserInterfaceItemIdentifier(rawValue: "MiaoTie.CardCell")

// MARK: - Card Cell (NSCollectionViewItem)

/// Reusable collection view cell hosting a `ClipboardCardView`.
/// Provides O(visible) memory and native scroll performance.
final class ClipboardCardCell: NSCollectionViewItem {

    private let cardView = ClipboardCardView()

    var clipboardItem: ClipboardItem? {
        didSet { updateContent() }
    }

    var isCardSelected: Bool = false {
        didSet { updateVisualState() }
    }

    var onCardTap: (() -> Void)? {
        didSet { cardView.onTap = onCardTap }
    }

    var onCardSingleClick: (() -> Void)? {
        didSet { cardView.onSingleClick = onCardSingleClick }
    }

    var onCardDelete: (() -> Void)? {
        didSet { cardView.onDelete = onCardDelete }
    }

    var onCardShare: (() -> Void)? {
        didSet { cardView.onShare = onCardShare }
    }

    override func loadView() {
        view = NSView(frame: NSRect(origin: .zero, size: NSSize(width: 160, height: 165)))
        view.wantsLayer = true
        view.layer?.cornerRadius = 14
        view.layer?.masksToBounds = false

        cardView.translatesAutoresizingMaskIntoConstraints = false
        cardView.onHoverChange = { [weak self] in
            self?.updateVisualState()
        }
        view.addSubview(cardView)
        NSLayoutConstraint.activate([
            cardView.topAnchor.constraint(equalTo: view.topAnchor),
            cardView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            cardView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            cardView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    private func updateContent() {
        cardView.item = clipboardItem
    }

    private func updateVisualState() {
        cardView.isSelected = isCardSelected
        let scale: CGFloat = isCardSelected ? 1.06 : cardView.isHovered ? 1.04 : 1.0
        let duration: CFTimeInterval = isCardSelected ? 0.25 : 0.08
        let timingFunction = isCardSelected
            ? CAMediaTimingFunction(controlPoints: 0.55, 0.055, 0.675, 0.19)
            : CAMediaTimingFunction(name: .easeOut)
        let newTransform = CATransform3DMakeScale(scale, scale, 1)

        guard let layer = view.layer else {
            view.layer?.transform = newTransform
            return
        }

        let fromValue = layer.presentation()?.transform ?? layer.transform
        let anim = CABasicAnimation(keyPath: "transform")
        anim.fromValue = NSValue(caTransform3D: fromValue)
        anim.toValue = NSValue(caTransform3D: newTransform)
        anim.duration = duration
        anim.timingFunction = timingFunction
        anim.fillMode = .forwards
        anim.isRemovedOnCompletion = false
        layer.add(anim, forKey: "transformScale")
        layer.transform = newTransform
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        view.layer?.removeAnimation(forKey: "transformScale")
        view.layer?.removeAllAnimations()
        cardView.isHovered = false
        cardView.resetGlow()
        cardView.resetForReuse()
        cardView.alphaValue = 1.0
        cardView.layer?.opacity = 1.0
        cardView.layer?.removeAllAnimations()
        cardView.layer?.transform = CATransform3DIdentity
        clipboardItem = nil
        isCardSelected = false
        onCardTap = nil
        onCardSingleClick = nil
        onCardDelete = nil
        onCardShare = nil
        view.layer?.transform = CATransform3DIdentity
    }
}

// MARK: - Card View (Pure AppKit)

/// High-performance AppKit card view for clipboard items.
/// Supports hover glow, selection highlight, async image loading, and delete/share actions.
final class ClipboardCardView: NSView {

    var item: ClipboardItem? {
        didSet {
            imageLoadItemId = item?.id
            updateContent()
        }
    }

    var isSelected: Bool = false {
        didSet { updateSelection() }
    }

    var isHovered: Bool = false {
        didSet {
            updateSelection()
            updateGlowVisibility()
        }
    }

    var onTap: (() -> Void)?
    var onSingleClick: (() -> Void)?
    var onHoverChange: (() -> Void)?
    var onDelete: (() -> Void)?
    var onShare: (() -> Void)?

    // Async image loading
    private var imageLoadTask: Task<Void, Never>?
    private var imageLoadItemId: UUID?

    // MARK: - Subviews

    private let blurBackground = NSVisualEffectView()
    private let tintOverlay = NSView()
    private let glowOverlay = NSView()
    private let glowGradient = CAGradientLayer()
    private let typeIconView = NSImageView()
    private let typeLabel = NSTextField(labelWithString: "")
    private let contentLabel = NSTextField(labelWithString: "")
    private let imagePreviewView = NSImageView()
    private let timeLabel = NSTextField(labelWithString: "")
    private let sourceAppIconView = NSImageView()
    private let deleteButton = NSButton()
    private var deleteBg = NSView()
    private let shareButton = NSButton()
    private var shareBg = NSView()
    private var mouseDownPos: NSPoint = .zero

    /// Shared across all card views: last time arrow keys were used.
    static var lastKeyboardNavTime: TimeInterval = 0

    private static var lastClickItemId: UUID?
    private static var lastClickTime: TimeInterval = 0

    private var imageBottomConstraint: NSLayoutConstraint?
    private var imageHeightConstraint: NSLayoutConstraint?

    private var mouseLocation: NSPoint = .zero
    private var trackingArea: NSTrackingArea?

    // MARK: - Init

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setupView()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupView()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: - Setup

    private func setupView() {
        wantsLayer = true
        layer?.cornerRadius = 14
        layer?.masksToBounds = true

        // Scroll notification: reset hover when card strip scrolls
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(cardStripDidScroll),
            name: .miaoTieCardStripDidScroll,
            object: nil
        )

        // 1. Blur background
        blurBackground.material = .hudWindow
        blurBackground.state = .active
        blurBackground.blendingMode = .behindWindow
        blurBackground.wantsLayer = true
        blurBackground.layer?.cornerRadius = 14
        blurBackground.layer?.masksToBounds = true
        blurBackground.translatesAutoresizingMaskIntoConstraints = false
        addSubview(blurBackground)

        // 2. Tint overlay
        tintOverlay.wantsLayer = true
        tintOverlay.layer?.backgroundColor = NSColor.clear.cgColor
        tintOverlay.alphaValue = 0
        tintOverlay.translatesAutoresizingMaskIntoConstraints = false
        addSubview(tintOverlay)

        // 3. Glow overlay
        glowOverlay.wantsLayer = true
        glowOverlay.layer?.backgroundColor = .clear
        glowOverlay.alphaValue = 0
        glowOverlay.translatesAutoresizingMaskIntoConstraints = false
        glowGradient.type = .radial
        glowGradient.colors = [
            NSColor.white.withAlphaComponent(0.0).cgColor,
            NSColor.white.withAlphaComponent(0.04).cgColor,
            NSColor.white.withAlphaComponent(0.0).cgColor,
        ]
        glowGradient.locations = [0, 0.5, 1]
        glowOverlay.layer?.addSublayer(glowGradient)
        addSubview(glowOverlay)

        // 4. Type icon
        typeIconView.imageScaling = .scaleProportionallyUpOrDown
        typeIconView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(typeIconView)

        // 5. Type label
        typeLabel.font = .systemFont(ofSize: 10.5, weight: .medium)
        typeLabel.textColor = .secondaryLabelColor
        typeLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(typeLabel)

        // 6. Content label
        contentLabel.font = .systemFont(ofSize: 12.5)
        contentLabel.textColor = .labelColor
        contentLabel.maximumNumberOfLines = 5
        contentLabel.lineBreakMode = .byWordWrapping
        contentLabel.translatesAutoresizingMaskIntoConstraints = false
        contentLabel.setContentHuggingPriority(.defaultLow, for: .vertical)
        contentLabel.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        addSubview(contentLabel)

        // 7. Image preview
        imagePreviewView.imageScaling = .scaleProportionallyUpOrDown
        imagePreviewView.wantsLayer = true
        imagePreviewView.layer?.cornerRadius = 6
        imagePreviewView.layer?.masksToBounds = true
        imagePreviewView.translatesAutoresizingMaskIntoConstraints = false
        imagePreviewView.isHidden = true
        addSubview(imagePreviewView)

        // 8. Time label
        timeLabel.font = .systemFont(ofSize: 9.5, weight: .medium)
        timeLabel.textColor = .secondaryLabelColor
        timeLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(timeLabel)

        // 8.5. Source app icon (bottom-left)
        sourceAppIconView.imageScaling = .scaleProportionallyUpOrDown
        sourceAppIconView.wantsLayer = true
        sourceAppIconView.layer?.cornerRadius = 3
        sourceAppIconView.layer?.masksToBounds = true
        sourceAppIconView.translatesAutoresizingMaskIntoConstraints = false
        sourceAppIconView.isHidden = true
        addSubview(sourceAppIconView)

        // Layout constraints
        NSLayoutConstraint.activate([
            blurBackground.topAnchor.constraint(equalTo: topAnchor),
            blurBackground.leadingAnchor.constraint(equalTo: leadingAnchor),
            blurBackground.trailingAnchor.constraint(equalTo: trailingAnchor),
            blurBackground.bottomAnchor.constraint(equalTo: bottomAnchor),

            tintOverlay.topAnchor.constraint(equalTo: topAnchor),
            tintOverlay.leadingAnchor.constraint(equalTo: leadingAnchor),
            tintOverlay.trailingAnchor.constraint(equalTo: trailingAnchor),
            tintOverlay.bottomAnchor.constraint(equalTo: bottomAnchor),

            glowOverlay.topAnchor.constraint(equalTo: topAnchor),
            glowOverlay.leadingAnchor.constraint(equalTo: leadingAnchor),
            glowOverlay.trailingAnchor.constraint(equalTo: trailingAnchor),
            glowOverlay.bottomAnchor.constraint(equalTo: bottomAnchor),

            typeIconView.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            typeIconView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            typeIconView.widthAnchor.constraint(equalToConstant: 18),
            typeIconView.heightAnchor.constraint(equalToConstant: 18),

            typeLabel.centerYAnchor.constraint(equalTo: typeIconView.centerYAnchor),
            typeLabel.leadingAnchor.constraint(equalTo: typeIconView.trailingAnchor, constant: 6),

            contentLabel.topAnchor.constraint(equalTo: typeIconView.bottomAnchor, constant: 10),
            contentLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            contentLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            contentLabel.bottomAnchor.constraint(lessThanOrEqualTo: timeLabel.topAnchor, constant: -6),

            imagePreviewView.topAnchor.constraint(equalTo: typeIconView.bottomAnchor, constant: 6),
            imagePreviewView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            imagePreviewView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),

            timeLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            timeLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -10),

            sourceAppIconView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            sourceAppIconView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -10),
            sourceAppIconView.widthAnchor.constraint(equalToConstant: 14),
            sourceAppIconView.heightAnchor.constraint(equalToConstant: 14),
        ])

        imageBottomConstraint = imagePreviewView.bottomAnchor.constraint(lessThanOrEqualTo: timeLabel.topAnchor, constant: -6)
        imageHeightConstraint = imagePreviewView.heightAnchor.constraint(equalToConstant: 80)
        imageHeightConstraint?.priority = .defaultHigh

        // 9. Action buttons
        let btnSize: CGFloat = 28
        let bgCorner: CGFloat = btnSize / 2

        func configureButtonBg(_ v: NSView) {
            v.wantsLayer = true
            v.layer?.cornerRadius = bgCorner
            v.layer?.masksToBounds = true
            v.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.38).cgColor
            v.layer?.borderColor = NSColor.white.withAlphaComponent(0.18).cgColor
            v.layer?.borderWidth = 0.8
            v.alphaValue = 0
            v.translatesAutoresizingMaskIntoConstraints = false
            v.shadow = NSShadow()
            v.layer?.shadowColor = NSColor.black.withAlphaComponent(0.3).cgColor
            v.layer?.shadowRadius = 4
            v.layer?.shadowOpacity = 1
            v.layer?.shadowOffset = CGSize(width: 0, height: 2)
        }

        configureButtonBg(deleteBg)
        addSubview(deleteBg)
        deleteButton.image = NSImage(systemSymbolName: "trash.fill", accessibilityDescription: "删除")
        deleteButton.isBordered = false
        deleteButton.bezelStyle = .inline
        deleteButton.wantsLayer = true
        deleteButton.contentTintColor = NSColor.white
        deleteButton.alphaValue = 0
        deleteButton.translatesAutoresizingMaskIntoConstraints = false
        deleteButton.target = self
        deleteButton.action = #selector(handleDelete)
        addSubview(deleteButton)

        configureButtonBg(shareBg)
        addSubview(shareBg)
        shareButton.image = NSImage(systemSymbolName: "square.and.arrow.up", accessibilityDescription: "分享")
        shareButton.isBordered = false
        shareButton.bezelStyle = .inline
        shareButton.wantsLayer = true
        shareButton.contentTintColor = NSColor.white
        shareButton.alphaValue = 0
        shareButton.translatesAutoresizingMaskIntoConstraints = false
        shareButton.target = self
        shareButton.action = #selector(handleShare)
        addSubview(shareButton)

        NSLayoutConstraint.activate([
            shareBg.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -5),
            shareBg.topAnchor.constraint(equalTo: topAnchor, constant: 5),
            shareBg.widthAnchor.constraint(equalToConstant: btnSize),
            shareBg.heightAnchor.constraint(equalToConstant: btnSize),

            shareButton.centerXAnchor.constraint(equalTo: shareBg.centerXAnchor),
            shareButton.centerYAnchor.constraint(equalTo: shareBg.centerYAnchor),
            shareButton.widthAnchor.constraint(equalToConstant: 20),
            shareButton.heightAnchor.constraint(equalToConstant: 20),

            deleteBg.trailingAnchor.constraint(equalTo: shareBg.leadingAnchor, constant: -5),
            deleteBg.centerYAnchor.constraint(equalTo: shareBg.centerYAnchor),
            deleteBg.widthAnchor.constraint(equalToConstant: btnSize),
            deleteBg.heightAnchor.constraint(equalToConstant: btnSize),

            deleteButton.centerXAnchor.constraint(equalTo: deleteBg.centerXAnchor),
            deleteButton.centerYAnchor.constraint(equalTo: deleteBg.centerYAnchor),
            deleteButton.widthAnchor.constraint(equalToConstant: 20),
            deleteButton.heightAnchor.constraint(equalToConstant: 20),
        ])

        setupTrackingArea()
    }

    // MARK: - Layout & Tracking

    override func viewDidMoveToSuperview() {
        super.viewDidMoveToSuperview()
        if superview == nil {
            // Scrolled offscreen / reused — drop hover state immediately
            isHovered = false
            glowOverlay.alphaValue = 0
        }
    }

    override func layout() {
        super.layout()
        glowGradient.frame = glowOverlay.bounds
    }

    private func setupTrackingArea() {
        if let old = trackingArea { removeTrackingArea(old) }
        let ta = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .mouseMoved, .activeInActiveApp],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(ta)
        self.trackingArea = ta
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        setupTrackingArea()
    }

    // MARK: - Mouse Events

    override func mouseEntered(with event: NSEvent) {
        isHovered = true
        mouseLocation = convert(event.locationInWindow, from: nil)
        updateGlowPosition(animated: false)
        onHoverChange?()
    }

    override func mouseExited(with event: NSEvent) {
        isHovered = false
        glowOverlay.alphaValue = 0  // Force immediate hide to avoid animation lag
        onHoverChange?()
    }

    override func mouseMoved(with event: NSEvent) {
        mouseLocation = convert(event.locationInWindow, from: nil)
        updateGlowPosition(animated: true)
        Self.lastKeyboardNavTime = 0
    }

    /// Card strip scrolled — clear hover because the card may have moved under the mouse.
    @objc private func cardStripDidScroll(_ notification: Notification) {
        guard isHovered, let window = self.window else { return }
        let mouseInWindow = window.mouseLocationOutsideOfEventStream
        let mouseInSelf = convert(mouseInWindow, from: nil)
        let expandedBounds = bounds.insetBy(dx: -2, dy: -2)
        if !expandedBounds.contains(mouseInSelf) {
            isHovered = false
            glowOverlay.alphaValue = 0
        }
    }

    override func mouseDown(with event: NSEvent) {
        mouseDownPos = convert(event.locationInWindow, from: nil)
    }

    override func mouseUp(with event: NSEvent) {
        let pos = convert(event.locationInWindow, from: nil)
        let delta = hypot(pos.x - mouseDownPos.x, pos.y - mouseDownPos.y)
        guard delta < 4 else { return }

        let buttonsVisible = (isSelected || isHovered)
        if buttonsVisible {
            let hitDelete = deleteBg.frame.contains(pos) || deleteButton.frame.contains(pos)
            let hitShare  = shareBg.frame.contains(pos) || shareButton.frame.contains(pos)
            if hitDelete || hitShare { return }
        }

        let now = ProcessInfo.processInfo.systemUptime
        let currentId = item?.id
        let isSameCard = (currentId != nil && currentId == Self.lastClickItemId)
        let withinWindow = (now - Self.lastClickTime) < NSEvent.doubleClickInterval

        Self.lastClickItemId = currentId
        Self.lastClickTime = now

        if isSameCard && withinWindow {
            onTap?()
        } else {
            onSingleClick?()
        }
    }

    // MARK: - Glow

    private func updateGlowPosition(animated: Bool) {
        let w = glowOverlay.bounds.width
        let h = glowOverlay.bounds.height
        guard w > 0, h > 0 else { return }

        let fx = mouseLocation.x / w
        let fy = mouseLocation.y / h
        let center = CGPoint(x: fx, y: fy)
        let edge = CGPoint(x: fx + 0.6, y: fy + 0.6)

        CATransaction.begin()
        CATransaction.setDisableActions(!animated)
        if animated {
            CATransaction.setAnimationDuration(0.2)
            CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(name: .easeOut))
        }
        glowGradient.startPoint = center
        glowGradient.endPoint = edge
        CATransaction.commit()
    }

    private func updateGlowVisibility() {
        let target: CGFloat = isHovered && !isSelected ? 1.0 : 0.0
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = isHovered ? 0.35 : 0.5
            ctx.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            glowOverlay.animator().alphaValue = target
        }
    }

    func resetGlow() {
        glowOverlay.alphaValue = 0
    }

    func resetForReuse() {
        imageLoadTask?.cancel()
        imageLoadTask = nil
        imageLoadItemId = nil
        deleteButton.isEnabled = true
        shareButton.isEnabled = true
        sourceAppIconView.image = nil
        sourceAppIconView.isHidden = true
    }

    // MARK: - Content Update

    private func updateContent() {
        guard let item = item else {
            typeIconView.image = nil
            typeLabel.stringValue = ""
            contentLabel.stringValue = ""
            imagePreviewView.image = nil
            imagePreviewView.isHidden = true
            contentLabel.isHidden = false
            imageHeightConstraint?.isActive = false
            imageBottomConstraint?.isActive = false
            timeLabel.stringValue = ""
            sourceAppIconView.image = nil
            sourceAppIconView.isHidden = true
            tintOverlay.layer?.backgroundColor = NSColor.clear.cgColor
            return
        }

        // Type icon + label
        let iconName = item.type.sfSymbol
        let iconPointSize: CGFloat = (item.type == .ios || item.type == .swift) ? 13 : 14
        if let brandImg = item.type.brandImage {
            typeIconView.image = brandImg
            typeIconView.imageScaling = .scaleProportionallyUpOrDown
            typeIconView.contentTintColor = nil
        } else if let cached = SymbolIconCache.shared.icon(named: iconName, pointSize: iconPointSize, weight: .medium) {
            typeIconView.image = cached
            typeIconView.imageScaling = (item.type == .ios || item.type == .swift) ? .scaleProportionallyDown : .scaleProportionallyUpOrDown
            typeIconView.contentTintColor = item.type.tintColor
        }
        typeLabel.stringValue = item.displayLabel

        // Type tint
        applyTint(for: item.type)

        // Image preview or text content
        if let imgData = item.imageData, !imgData.isEmpty {
            imageLoadTask?.cancel()
            imagePreviewView.image = nil
            imagePreviewView.isHidden = true
            contentLabel.isHidden = false
            imageHeightConstraint?.isActive = false
            imageBottomConstraint?.isActive = false
            let displayText = item.displayContent
            let maxLen = 200
            contentLabel.stringValue = displayText.count > maxLen
                ? String(displayText.prefix(maxLen)) + "…"
                : (displayText.isEmpty ? "(空白)" : displayText)

            let itemId = item.id
            imageLoadTask = Task { @MainActor [weak self] in
                guard let self else { return }
                if let img = await ImageDecodeCache.shared.loadImage(for: itemId, data: imgData),
                   self.imageLoadItemId == itemId,
                   !Task.isCancelled {
                    self.imagePreviewView.image = img
                    self.imagePreviewView.isHidden = false
                    self.contentLabel.isHidden = true
                    self.contentLabel.stringValue = ""
                    let maxWidth: CGFloat = 136
                    let maxHeight: CGFloat = 84
                    let sz = img.size
                    let fitted: CGFloat = (sz.width > 0 && sz.height > 0)
                        ? min(maxWidth * sz.height / sz.width, maxHeight)
                        : maxHeight
                    self.imageHeightConstraint?.constant = fitted
                    self.imageHeightConstraint?.isActive = true
                    self.imageBottomConstraint?.isActive = true
                }
            }
        } else {
            imagePreviewView.image = nil
            imagePreviewView.isHidden = true
            contentLabel.isHidden = false
            imageHeightConstraint?.isActive = false
            imageBottomConstraint?.isActive = false

            let displayText = item.displayContent
            let maxLen = 200
            if displayText.count > maxLen {
                contentLabel.stringValue = String(displayText.prefix(maxLen)) + "…"
            } else {
                contentLabel.stringValue = displayText.isEmpty ? "(空白)" : displayText
            }
        }

        // Relative time
        timeLabel.stringValue = relativeTimeString(from: item.timestamp)

        // Source app icon
        if let bundleID = item.sourceBundleID,
           let icon = SourceAppIconCache.shared.icon(for: bundleID) {
            sourceAppIconView.image = icon
            sourceAppIconView.isHidden = false
        } else {
            sourceAppIconView.image = nil
            sourceAppIconView.isHidden = true
        }
    }

    private func applyTint(for type: ClipboardContentType) {
        let color = type.tintColor
        tintOverlay.layer?.backgroundColor = color.withAlphaComponent(0.12).cgColor
        tintOverlay.alphaValue = 1
    }

    private func relativeTimeString(from date: Date) -> String {
        let now = Date()
        let diff = Int(now.timeIntervalSince(date))
        if diff < 0 { return "刚刚" }
        if diff < 60 { return "刚刚" }
        if diff < 3600 { return "\(diff / 60)分钟前" }
        if diff < 86400 { return "\(diff / 3600)小时前" }
        if diff < 2592000 { return "\(diff / 86400)天前" }
        return "更早"
    }

    // MARK: - Selection

    private func updateSelection() {
        if isSelected {
            // Accent border + subtle inner tint + light elevation
            layer?.borderColor = DesignSystem.accentNS.withAlphaComponent(0.55).cgColor
            layer?.borderWidth = 1.5
            layer?.shadowColor = DesignSystem.accentNS.withAlphaComponent(0.18).cgColor
            layer?.shadowRadius = 8
            layer?.shadowOpacity = 1
            layer?.shadowOffset = CGSize(width: 0, height: 1)
            blurBackground.material = .selection
            if let item = item {
                tintOverlay.layer?.backgroundColor = item.type.tintColor.withAlphaComponent(0.15).cgColor
            }
        } else if isHovered {
            // Subtle border + light elevation
            layer?.borderColor = NSColor.white.withAlphaComponent(0.18).cgColor
            layer?.borderWidth = 1.0
            layer?.shadowColor = NSColor.black.withAlphaComponent(0.10).cgColor
            layer?.shadowRadius = 4
            layer?.shadowOpacity = 1
            layer?.shadowOffset = CGSize(width: 0, height: 2)
            blurBackground.material = .hudWindow
            if let item = item {
                tintOverlay.layer?.backgroundColor = item.type.tintColor.withAlphaComponent(0.07).cgColor
            }
        } else {
            layer?.borderColor = NSColor.white.withAlphaComponent(0.06).cgColor
            layer?.borderWidth = 0.5
            layer?.shadowColor = nil
            layer?.shadowRadius = 0
            layer?.shadowOpacity = 0
            layer?.shadowOffset = .zero
            blurBackground.material = .hudWindow
            if let item = item {
                tintOverlay.layer?.backgroundColor = item.type.tintColor.withAlphaComponent(0.05).cgColor
            }
        }

        let keyboardActive = (ProcessInfo.processInfo.systemUptime - Self.lastKeyboardNavTime) < 0.5
        let shouldShow = isSelected || (isHovered && !keyboardActive)
        let buttonAlpha: CGFloat = shouldShow ? 1 : 0

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = shouldShow ? 0.35 : 0.15
            ctx.timingFunction = CAMediaTimingFunction(name: shouldShow ? .easeOut : .easeIn)
            deleteBg.animator().alphaValue = buttonAlpha
            deleteButton.animator().alphaValue = buttonAlpha
            shareBg.animator().alphaValue = buttonAlpha
            shareButton.animator().alphaValue = buttonAlpha
        }

        // Spring scale animation for buttons
        let targetScale: CGFloat = shouldShow ? 1.0 : 0.75
        let springAnim = CASpringAnimation(keyPath: "transform.scale")
        springAnim.fromValue = shouldShow ? 0.75 : 1.0
        springAnim.toValue = targetScale
        springAnim.duration = shouldShow ? 0.45 : 0.12
        springAnim.damping = shouldShow ? 12 : 20
        springAnim.stiffness = shouldShow ? 300 : 500
        springAnim.mass = 0.6
        springAnim.fillMode = .forwards
        springAnim.isRemovedOnCompletion = false
        for v in [deleteBg as NSView, shareBg, deleteButton, shareButton] {
            guard let layer = v.layer else { continue }
            layer.add(springAnim, forKey: "btnSpring")
            layer.transform = CATransform3DMakeScale(targetScale, targetScale, 1)
        }
    }

    // MARK: - Actions

    @objc private func handleDelete() {
        guard let layer = self.layer else { onDelete?(); return }
        guard layer.animation(forKey: "deleteAnim") == nil else { return }
        deleteButton.isEnabled = false

        let flash = CALayer()
        flash.frame = bounds
        flash.backgroundColor = NSColor.white.withAlphaComponent(0.18).cgColor
        flash.opacity = 0
        layer.addSublayer(flash)

        let flashAnim = CABasicAnimation(keyPath: "opacity")
        flashAnim.fromValue = 0; flashAnim.toValue = 1
        flashAnim.duration = 0.05; flashAnim.autoreverses = true
        flashAnim.timingFunction = CAMediaTimingFunction(name: .easeOut)
        CATransaction.begin()
        CATransaction.setCompletionBlock { flash.removeFromSuperlayer() }
        flash.add(flashAnim, forKey: nil)
        CATransaction.commit()

        let scaleAnim = CABasicAnimation(keyPath: "transform.scale")
        scaleAnim.fromValue = 1.0; scaleAnim.toValue = 0.65
        scaleAnim.timingFunction = CAMediaTimingFunction(name: .easeIn)

        let opacityAnim = CABasicAnimation(keyPath: "opacity")
        opacityAnim.fromValue = 1.0; opacityAnim.toValue = 0.0

        let yAnim = CABasicAnimation(keyPath: "transform.translation.y")
        yAnim.fromValue = 0; yAnim.toValue = -8

        let group = CAAnimationGroup()
        group.animations = [scaleAnim, opacityAnim, yAnim]
        group.duration = 0.22
        group.fillMode = .forwards
        group.isRemovedOnCompletion = false
        group.timingFunction = CAMediaTimingFunction(name: .easeIn)
        layer.add(group, forKey: "deleteAnim")

        layer.opacity = 0
        layer.transform = CATransform3DConcat(
            CATransform3DMakeScale(0.65, 0.65, 1),
            CATransform3DMakeTranslation(0, -8, 0)
        )

        let deleteBlock = onDelete
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
            deleteBlock?()
        }
    }

    @objc private func handleShare() {
        onShare?()
    }
}
