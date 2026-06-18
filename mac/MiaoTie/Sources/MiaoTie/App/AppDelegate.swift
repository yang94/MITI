import AppKit
import SwiftUI
import CoreGraphics

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var menuBarController: MenuBarController!
    private var quickActionsPanel: QuickActionsPanel?
    private var clipboardPanel: ClipboardPanel?
    private var settingsPanel: SettingsPanel?
    private var copyPillPanel: CopyPillPanel?
    private var eventTap: CFMachPort?
    private var tapRunLoopSource: CFRunLoopSource?
    private var tapRetryTimer: Timer?
    private var isPanelShowing = false
    private var permissionAlertShown = false

    // MARK: - Ctrl Double-Tap Tracking
    private var lastCtrlPressTime: CFTimeInterval = 0
    private var keyDownSinceCtrlPress = false
    private let ctrlDoubleTapWindow: CFTimeInterval = 0.35
    private let ctrlMinInterval: CFTimeInterval = 0.03   // 30ms: filters ghost events from single physical press

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Force the process display name so Accessibility panel shows "妙贴"
        // (Xcode runs a bare executable; the .app bundle Name is not visible otherwise)
        ProcessInfo.processInfo.processName = "妙贴"

        // Start monitoring if auto-start is enabled
        if SettingsManager.shared.autoStartMonitoring {
            ClipboardManager.shared.startMonitoring()
        }

        // Wire up copy pill — shows when new clipboard content is detected
        ClipboardManager.shared.onNewItemDetected = { [weak self] item in
            guard let self, !self.isPanelShowing else { return }
            self.showCopyPill(for: item)
        }

        menuBarController = MenuBarController(
            onQuickActions: { [weak self] in self?.toggleQuickActions() },
            onClipboard: { [weak self] in self?.showClipboardPanel() },
            onSettings: { [weak self] in self?.showSettings() }
        )
        setupClipboardEventTap()

        // Retry tap setup periodically (user may grant permission later)
        tapRetryTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { [weak self] _ in
            guard let self else { return }

            // If tap is already active, stop retrying
            if let tap = self.eventTap, CGEvent.tapIsEnabled(tap: tap) {
                self.tapRetryTimer?.invalidate()
                self.tapRetryTimer = nil
                return
            }

            // Check permission status
            let trusted = AXIsProcessTrusted()
            if trusted {
                // Has permission but tap not active — try recreating
                self.setupClipboardEventTap()
            } else if !self.permissionAlertShown {
                self.permissionAlertShown = true
                DispatchQueue.main.async {
                    self.showPermissionAlert()
                }
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        tapRetryTimer?.invalidate()
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        if let source = tapRunLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetCurrent(), source, .commonModes)
        }
    }

    // MARK: - Permission Alert

    private func showPermissionAlert() {
        let alert = NSAlert()
        alert.messageText = "需要辅助功能权限"
        alert.informativeText = """
        妙贴 需要「辅助功能」权限来监听快速双击 Ctrl 弹出灵动板，
        以及监听 ⇧⌘空格 快捷键呼出快捷操作面板。

        授权步骤：
        1. 点击下方「打开系统设置」
        2. 在「辅助功能」列表中找到 妙贴 并勾选 ✅
        3. 返回任意 App，快速双击 Ctrl 即可体验

        不需要这些功能？仍可通过菜单栏图标使用快捷操作面板。
        """
        alert.alertStyle = .informational
        alert.addButton(withTitle: "打开系统设置")
        alert.addButton(withTitle: "稍后")

        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                NSWorkspace.shared.open(url)
            }
        }
    }

    // MARK: - Settings Panel

    func showSettings() {
        settingsPanel?.close()
        let panel = SettingsPanel()
        panel.show()
        settingsPanel = panel
    }

    // MARK: - Quick Actions Panel

    func toggleQuickActions() {
        if let panel = quickActionsPanel, panel.isVisible {
            panel.close()
        } else {
            quickActionsPanel?.close()
            let panel = QuickActionsPanel()
            panel.show()
            quickActionsPanel = panel
        }
    }

    // MARK: - Clipboard Panel (Glass Panel)

    func showClipboardPanel() {
        print("[Panel] showClipboardPanel() called, isPanelShowing=\(isPanelShowing)")
        // Dismiss the copy pill if it's visible (keep reference for reuse)
        copyPillPanel?.dismiss(animated: false)

        // If panel was showing but is no longer visible (e.g., lost focus due to
        // transient behavior), reset the flag so we can show it again.
        if isPanelShowing && clipboardPanel?.isVisible != true {
            isPanelShowing = false
        }
        guard !isPanelShowing else { print("[Panel] >>> BLOCKED: isPanelShowing=true"); return }

        isPanelShowing = true

        // Reset Ctrl double-tap tracking so next gesture starts fresh
        lastCtrlPressTime = 0
        keyDownSinceCtrlPress = false

        clipboardPanel?.close()
        let panel = ClipboardPanel(
            onSelectAndPaste: { [weak self] item in
                self?.selectAndPaste(item)
            },
            onDismiss: { [weak self] in
                print("[Panel] onDismiss fired, will reset isPanelShowing in 0.5s")
                self?.clipboardPanel?.hidePanel()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    self?.isPanelShowing = false
                    print("[Panel] isPanelShowing -> false")
                }
            }
        )
        clipboardPanel = panel
        panel.showPanel()
    }

    // MARK: - Copy Pill

    /// Show a small floating pill when the user copies something.
    /// Reuses the panel across copy events to avoid window/view-creation overhead.
    private func showCopyPill(for item: ClipboardItem) {
        if let pill = copyPillPanel {
            pill.show(with: item)
            return
        }

        let pill = CopyPillPanel { [weak self] in
            self?.showClipboardPanel()
        }
        pill.show(with: item)
        copyPillPanel = pill
    }

    private func selectAndPaste(_ item: ClipboardItem) {
        ClipboardManager.shared.copyToClipboard(item)
        clipboardPanel?.hidePanel()

        // Panel is key-only (no NSApp.activate), so the previous app never lost focus.
        // Just wait for the panel to finish hiding, then send Cmd+V to the frontmost app.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            self.simulatePaste()
            self.isPanelShowing = false
        }
    }

    // MARK: - Simulate Paste

    private func simulatePaste() {
        let source = CGEventSource(stateID: .combinedSessionState)
        let cmdKey: CGKeyCode = 0x37
        let vKey: CGKeyCode = 0x09

        guard let cmdDown = CGEvent(keyboardEventSource: source, virtualKey: cmdKey, keyDown: true),
              let vDown = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: true),
              let vUp = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: false),
              let cmdUp = CGEvent(keyboardEventSource: source, virtualKey: cmdKey, keyDown: false)
        else { return }

        let cmdMask = CGEventFlags.maskCommand.rawValue
        vDown.flags = CGEventFlags(rawValue: cmdMask)
        vUp.flags = CGEventFlags(rawValue: cmdMask)

        cmdDown.post(tap: .cgAnnotatedSessionEventTap)
        usleep(1000)
        vDown.post(tap: .cgAnnotatedSessionEventTap)
        usleep(1000)
        vUp.post(tap: .cgAnnotatedSessionEventTap)
        usleep(1000)
        cmdUp.post(tap: .cgAnnotatedSessionEventTap)
    }

    // MARK: - CGEvent Tap (Double-Tap Ctrl + Cmd+C + Cmd+Shift+Space)

    private func setupClipboardEventTap() {
        if let existingTap = eventTap, CGEvent.tapIsEnabled(tap: existingTap) {
            return
        }

        // Trigger system permission prompt
        let opts = [kAXTrustedCheckOptionPrompt.takeRetainedValue() as String: true] as CFDictionary
        let _ = AXIsProcessTrustedWithOptions(opts)

        // Listen to both keyDown and flagsChanged (modifier keys like Ctrl)
        let keyDownMask     = CGEventMask(1 << CGEventType.keyDown.rawValue)
        let flagsChangedMask = CGEventMask(1 << CGEventType.flagsChanged.rawValue)
        let eventMask = keyDownMask | flagsChangedMask

        let selfPtr = Unmanaged.passUnretained(self).toOpaque()

        let tapCallback: CGEventTapCallBack = { (proxy, type, event, refcon) -> Unmanaged<CGEvent>? in
            guard let refcon = refcon else {
                return Unmanaged.passUnretained(event)
            }
            let delegate = Unmanaged<AppDelegate>.fromOpaque(refcon).takeUnretainedValue()

            // ── flagsChanged: detect Ctrl double-tap ──
            if type == .flagsChanged {
                let keyCode  = Int64(event.getIntegerValueField(.keyboardEventKeycode))
                let rawFlags = event.flags.rawValue
                let ctrlMask = UInt64(CGEventFlags.maskControl.rawValue)
                let ctrlHeld = (rawFlags & ctrlMask) != 0
                print("[FlagsChanged] keyCode=0x\(String(keyCode, radix: 16)) ctrlHeld=\(ctrlHeld) rawFlags=0x\(String(rawFlags, radix: 16)) type=\(type.rawValue)")

                // Ctrl key (keyCode 0x3B) pressed down
                if keyCode == 0x3B && ctrlHeld {
                    let now = CACurrentMediaTime()
                    let elapsed = now - delegate.lastCtrlPressTime

                    let e1 = elapsed > delegate.ctrlMinInterval
                    let e2 = elapsed < delegate.ctrlDoubleTapWindow
                    let e3 = !delegate.keyDownSinceCtrlPress
                    print("[CtrlTap] elapsed=\(String(format: "%.4f", elapsed))s  cond=(e1:\(e1) e2:\(e2) e3:\(e3))  lastPress=\(String(format: "%.4f", delegate.lastCtrlPressTime))  dirty=\(delegate.keyDownSinceCtrlPress)")

                    if e1 && e2 && e3 {
                        // Double-tap Ctrl detected — show clipboard panel
                        print("[CtrlTap] >>> TRIGGER! Showing clipboard panel")
                        delegate.lastCtrlPressTime = 0
                        delegate.keyDownSinceCtrlPress = false
                        DispatchQueue.main.async {
                            delegate.showClipboardPanel()
                        }
                    } else {
                        print("[CtrlTap] --- tap #1, recording time")
                        delegate.lastCtrlPressTime = now
                        delegate.keyDownSinceCtrlPress = false
                    }
                }

                // Always pass through modifier events
                return Unmanaged.passUnretained(event)
            }

            // ── keyDown ──
            guard type == .keyDown else {
                return Unmanaged.passUnretained(event)
            }

            // Record that a regular key was pressed (resets Ctrl double-tap window)
            delegate.keyDownSinceCtrlPress = true
            let keyCode = Int64(event.getIntegerValueField(.keyboardEventKeycode))
            print("[KeyDown] keyCode=0x\(String(keyCode, radix: 16))  dirty=\(delegate.keyDownSinceCtrlPress)")
            let rawFlags = event.flags.rawValue
            let cmdMask   = UInt64(CGEventFlags.maskCommand.rawValue)
            let shiftMask = UInt64(CGEventFlags.maskShift.rawValue)
            let optMask   = UInt64(CGEventFlags.maskAlternate.rawValue)
            let ctrlMask  = UInt64(CGEventFlags.maskControl.rawValue)

            let hasCmd   = (rawFlags & cmdMask) != 0
            let hasShift = (rawFlags & shiftMask) != 0
            let hasOpt   = (rawFlags & optMask) != 0
            let hasCtrl  = (rawFlags & ctrlMask) != 0

            // ⌘C (only Cmd, no other modifiers) — observe copy to show pill
            if hasCmd && !hasShift && !hasOpt && !hasCtrl && keyCode == 0x08 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                    guard !delegate.isPanelShowing,
                          let item = ClipboardManager.shared.items.first else { return }
                    delegate.showCopyPill(for: item)
                }
                // Pass through — do not intercept Cmd+C
            }

            // ⇧⌘空格 (Cmd+Shift+Space) — Quick Actions panel
            if hasCmd && hasShift && !hasOpt && !hasCtrl && keyCode == 0x31 {
                DispatchQueue.main.async {
                    delegate.toggleQuickActions()
                }
                return nil
            }

            return Unmanaged.passUnretained(event)
        }

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: eventMask,
            callback: tapCallback,
            userInfo: selfPtr
        ) else {
            print("⚠️ 妙贴: 快捷键拦截未就绪 (权限: \(AXIsProcessTrusted() ? "✅" : "❌"))")
            return
        }

        eventTap = tap
        tapRunLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetCurrent(), tapRunLoopSource, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        print("✅ 妙贴: 双击 Ctrl 拦截已激活")
        permissionAlertShown = false
        tapRetryTimer?.invalidate()
        tapRetryTimer = nil
    }

}
