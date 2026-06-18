import AppKit
import Combine

final class MenuBarController: NSObject {
    private var statusItem: NSStatusItem!
    private let onQuickActions: () -> Void
    private let onClipboard: () -> Void
    private let onSettings: () -> Void
    private var cancellables = Set<AnyCancellable>()

    init(onQuickActions: @escaping () -> Void,
         onClipboard: @escaping () -> Void,
         onSettings: @escaping () -> Void) {
        self.onQuickActions = onQuickActions
        self.onClipboard = onClipboard
        self.onSettings = onSettings
        super.init()
        setupMenuBar()
        setupBadgeObserver()
    }

    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusItem.button {
            button.image = createMenuBarIcon()
            button.image?.isTemplate = true
            button.toolTip = "妙贴 — 双击 Ctrl 唤起妙贴灵动板"
        }

        let menu = NSMenu()

        let headerItem = NSMenuItem()
        headerItem.view = createHeaderView()
        menu.addItem(headerItem)

        menu.addItem(.separator())

        let quickItem = menuItem("妙贴工具", icon: "sparkles", action: #selector(quickActionsTapped))
        quickItem.keyEquivalent = "k"
        quickItem.keyEquivalentModifierMask = [.command, .shift]
        menu.addItem(quickItem)

        let clipItem = menuItem("妙贴灵动", icon: "rectangle.on.rectangle", action: #selector(clipboardTapped))
        // Note: clipboard panel is triggered by double-tap Ctrl (CGEvent tap)
        menu.addItem(clipItem)

        menu.addItem(.separator())

        let settingsItem = menuItem("妙贴设置", icon: "gearshape", action: #selector(settingsTapped))
        settingsItem.keyEquivalent = ","
        settingsItem.keyEquivalentModifierMask = .command
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quitItem = menuItem("退出", icon: "power", action: #selector(quitTapped))
        quitItem.keyEquivalent = "q"
        quitItem.keyEquivalentModifierMask = .command
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    private func menuItem(_ title: String, icon: String, action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: "    \(title)", action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    private func createHeaderView() -> NSView {
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 200, height: 36))

        let appIconImage: NSImage = {
            if let path = Bundle.main.path(forResource: "AppIcon", ofType: "jpeg"),
               let img = NSImage(contentsOfFile: path) {
                let resized = NSImage(size: NSSize(width: 22, height: 22), flipped: false) { rect in
                    img.draw(in: rect)
                    return true
                }
                return resized
            }
            return NSImage(systemSymbolName: "sparkles", accessibilityDescription: "妙贴")!
        }()
        let iconView = NSImageView(image: appIconImage)
        iconView.wantsLayer = true
        iconView.layer?.cornerRadius = 5
        iconView.layer?.masksToBounds = true
        iconView.frame = NSRect(x: 12, y: 7, width: 22, height: 22)
        iconView.imageScaling = .scaleProportionallyUpOrDown
        view.addSubview(iconView)

        let label = NSTextField(labelWithString: "妙贴")
        label.font = .systemFont(ofSize: 13, weight: .bold)
        label.textColor = .labelColor
        label.frame = NSRect(x: 42, y: 9, width: 60, height: 18)
        view.addSubview(label)

        let hintLabel = NSTextField(labelWithString: "双击 Ctrl 唤起")
        hintLabel.font = .systemFont(ofSize: 9)
        hintLabel.textColor = .tertiaryLabelColor
        hintLabel.frame = NSRect(x: 130, y: 10, width: 60, height: 16)
        view.addSubview(hintLabel)

        return view
    }

    private func createMenuBarIcon() -> NSImage {
        let size = NSSize(width: 24, height: 18)
        let image = NSImage(size: size, flipped: false) { rect in
            let w = rect.width
            let h = rect.height
            let lineWidth: CGFloat = 1.8
            let r: CGFloat = 4
            let pad: CGFloat = 2

            // Two overlapping rounded rectangle outlines — representing "贴"
            let backRect = NSRect(x: w * 0.38, y: pad + 1, width: w * 0.38, height: h - pad * 2 - 1)
            let frontRect = NSRect(x: pad, y: pad + 2, width: w * 0.38, height: h - pad * 2 - 2)

            let back = NSBezierPath(roundedRect: backRect, xRadius: r, yRadius: r)
            let front = NSBezierPath(roundedRect: frontRect, xRadius: r, yRadius: r)

            back.lineWidth = lineWidth
            front.lineWidth = lineWidth

            NSColor.controlTextColor.setStroke()
            back.stroke()
            front.stroke()
            return true
        }
        image.isTemplate = true
        return image
    }

    // MARK: - Count Badge

    private func setupBadgeObserver() {
        let settings = SettingsManager.shared
        let clipboard = ClipboardManager.shared

        // Observe both badge toggle and clipboard item count
        settings.$showCountBadge
            .combineLatest(clipboard.$items.map(\.count))
            .receive(on: DispatchQueue.main)
            .sink { [weak self] showBadge, count in
                self?.updateButtonTitle(showBadge: showBadge, count: count)
            }
            .store(in: &cancellables)
    }

    private func updateButtonTitle(showBadge: Bool, count: Int) {
        guard let button = statusItem?.button else { return }

        if showBadge, count > 0 {
            button.title = "\(count)"
            button.font = NSFont.systemFont(ofSize: 11, weight: .medium)
        } else {
            button.title = ""
        }
    }

    @objc private func quickActionsTapped() { onQuickActions() }
    @objc private func clipboardTapped() { onClipboard() }
    @objc private func settingsTapped() { onSettings() }
    @objc private func quitTapped() { NSApp.terminate(nil) }
}
