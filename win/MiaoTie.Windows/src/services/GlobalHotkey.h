#pragma once

#include <QObject>
#include <QAbstractNativeEventFilter>
#include <chrono>

/// Detects double-tap Ctrl on Windows using raw input / keyboard hook
class GlobalHotkey : public QObject
{
    Q_OBJECT

public:
    explicit GlobalHotkey(QObject *parent = nullptr);
    ~GlobalHotkey() override;

    void start();
    void stop();

signals:
    void doubleCtrlDetected();
    void quickActionsHotkey(); // Ctrl+Shift+Space

private:
#ifdef Q_OS_WIN
    static LRESULT CALLBACK keyboardProc(int nCode, WPARAM wParam, LPARAM lParam);
    void onKeyEvent(bool keyDown, DWORD vkCode, DWORD flags);

    static GlobalHotkey *s_instance;
    HHOOK m_hook = nullptr;
#endif

    std::chrono::steady_clock::time_point m_lastCtrlPress;
    bool m_keyDownSinceCtrlPress = false;
    bool m_ctrlHeld = false;

    static constexpr double kDoubleTapWindow = 0.35; // seconds
    static constexpr double kMinInterval = 0.03;      // debounce
};
