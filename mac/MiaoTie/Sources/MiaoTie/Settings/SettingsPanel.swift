import AppKit
import SwiftUI

final class SettingsPanel: NSPanel {

    init() {
        // 新设计增加 padding 空间，实际视觉区域 460x600
        let contentSize = NSSize(width: 500, height: 640)
        super.init(
            contentRect: NSRect(origin: .zero, size: contentSize),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )

        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        animationBehavior = .utilityWindow
        hidesOnDeactivate = false
        isReleasedWhenClosed = false

        isMovableByWindowBackground = false
        setValue(false, forKey: "movable")

        let rootView = SettingsView(closeAction: { [weak self] in
            self?.close()
        })
        let hosting = NSHostingView(rootView: rootView)
        hosting.wantsLayer = true
        hosting.layer?.backgroundColor = NSColor.clear.cgColor
        hosting.layer?.isOpaque = false
        hosting.frame = NSRect(origin: .zero, size: contentSize)

        contentView = hosting
        center()
    }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseDragged || event.type == .rightMouseDragged {
            return
        }
        super.sendEvent(event)
    }

    func show() {
        makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
