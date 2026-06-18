#include "GlobalHotkey.h"

#ifdef Q_OS_WIN
#include <Windows.h>
#include <QDebug>
#endif

#ifdef Q_OS_WIN
GlobalHotkey *GlobalHotkey::s_instance = nullptr;
#endif

GlobalHotkey::GlobalHotkey(QObject *parent)
    : QObject(parent)
{
#ifdef Q_OS_WIN
    s_instance = this;
#endif
}

GlobalHotkey::~GlobalHotkey()
{
    stop();
}

void GlobalHotkey::start()
{
#ifdef Q_OS_WIN
    if (m_hook) return;

    m_hook = SetWindowsHookExW(WH_KEYBOARD_LL, keyboardProc,
                                GetModuleHandleW(nullptr), 0);
    if (m_hook) {
        qDebug() << "GlobalHotkey: keyboard hook installed";
    } else {
        qDebug() << "GlobalHotkey: failed to install hook, error=" << GetLastError();
    }
#endif
}

void GlobalHotkey::stop()
{
#ifdef Q_OS_WIN
    if (m_hook) {
        UnhookWindowsHookEx(m_hook);
        m_hook = nullptr;
    }
    s_instance = nullptr;
#endif
}

#ifdef Q_OS_WIN
LRESULT CALLBACK GlobalHotkey::keyboardProc(int nCode, WPARAM wParam, LPARAM lParam)
{
    if (nCode >= 0 && s_instance) {
        auto *p = reinterpret_cast<KBDLLHOOKSTRUCT *>(lParam);
        bool keyDown = (wParam == WM_KEYDOWN || wParam == WM_SYSKEYDOWN);
        s_instance->onKeyEvent(keyDown, p->vkCode, p->flags);
    }
    return CallNextHookEx(nullptr, nCode, wParam, lParam);
}

void GlobalHotkey::onKeyEvent(bool keyDown, DWORD vkCode, DWORD flags)
{
    if (vkCode == VK_CONTROL || vkCode == VK_LCONTROL || vkCode == VK_RCONTROL)
    {
        if (keyDown && !m_ctrlHeld) {
            m_ctrlHeld = true;
            auto now = std::chrono::steady_clock::now();
            double elapsed = std::chrono::duration<double>(now - m_lastCtrlPress).count();

            if (elapsed > kMinInterval && elapsed < kDoubleTapWindow && !m_keyDownSinceCtrlPress) {
                // Double-tap Ctrl detected!
                qDebug() << "GlobalHotkey: double Ctrl detected!";
                m_lastCtrlPress = {};
                m_keyDownSinceCtrlPress = false;
                emit doubleCtrlDetected();
            } else {
                m_lastCtrlPress = now;
                m_keyDownSinceCtrlPress = false;
            }
        } else if (!keyDown && m_ctrlHeld) {
            m_ctrlHeld = false;
        }
    }
    else if (keyDown)
    {
        // Check for Ctrl+Shift+Space (Quick Actions)
        bool ctrlDown = (GetAsyncKeyState(VK_CONTROL) & 0x8000) != 0;
        bool shiftDown = (GetAsyncKeyState(VK_SHIFT) & 0x8000) != 0;
        if (ctrlDown && shiftDown && vkCode == VK_SPACE) {
            qDebug() << "GlobalHotkey: Ctrl+Shift+Space detected!";
            emit quickActionsHotkey();
            return;
        }

        m_keyDownSinceCtrlPress = true;
    }
}
#endif
