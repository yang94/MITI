import AppKit
import SwiftUI

final class QuickActionsPanel: NSPanel {
    init() {
        let contentSize = NSSize(width: 700, height: 600)
        super.init(
            contentRect: NSRect(origin: .zero, size: contentSize),
            styleMask: [.borderless, .resizable, .closable],
            backing: .buffered,
            defer: false
        )

        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        animationBehavior = .utilityWindow
        isMovableByWindowBackground = true
        isReleasedWhenClosed = false
        minSize = NSSize(width: 600, height: 480)

        let rootView = QuickActionsView(panel: self)
        let hosting = IntrinsicSizedHostingView(rootView: rootView)
        hosting.autoresizingMask = [.width, .height]
        hosting.wantsLayer = true
        hosting.layer?.backgroundColor = NSColor.clear.cgColor
        hosting.layer?.isOpaque = false
        hosting.layer?.cornerRadius = 22
        hosting.layer?.masksToBounds = true

        contentView = hosting
        center()
    }

    func show() {
        // Activate the app briefly so the panel can become key and receive events.
        // With .accessory policy this won't show a Dock icon.
        NSApp.activate(ignoringOtherApps: true)
        makeKeyAndOrderFront(nil)
    }

    func closePanel() {
        orderOut(nil)
    }

    func quitApp() {
        NSApp.terminate(nil)
    }
}

/// NSHostingView subclass that suppresses SwiftUI intrinsic content size,
/// preventing Auto Layout conflicts with the window's frame constraints.
private final class IntrinsicSizedHostingView: NSHostingView<QuickActionsView> {
    override var intrinsicContentSize: NSSize { .zero }
}
