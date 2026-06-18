#pragma once

#include <QObject>
#include <memory>

class ClipboardManager;
class ClipboardPanel;
class CopyPillWidget;
class QuickActionsPanel;
class SettingsPanel;
class GlobalHotkey;
class QSystemTrayIcon;

class Application : public QObject
{
    Q_OBJECT

public:
    explicit Application(QObject *parent = nullptr);
    ~Application() override;

    void initialize();

private slots:
    void onDoubleCtrlTriggered();
    void onNewItemDetected(const QVariantMap &item);
    void onCopyPillClicked();
    void onQuickActionsHotkey();
    void toggleQuickActions();
    void showSettings();

private:
    void setupSystemTray();
    void setupClipboardMonitoring();
    void setupGlobalHotkeys();
    void showClipboardPanel();
    void showCopyPill(const QVariantMap &item);
    void simulatePaste();

    std::unique_ptr<ClipboardPanel> m_clipboardPanel;
    std::unique_ptr<CopyPillWidget> m_copyPill;
    std::unique_ptr<QuickActionsPanel> m_quickActionsPanel;
    std::unique_ptr<SettingsPanel> m_settingsPanel;
    std::unique_ptr<GlobalHotkey> m_globalHotkey;

    QSystemTrayIcon *m_trayIcon = nullptr;
    bool m_panelShowing = false;
};
