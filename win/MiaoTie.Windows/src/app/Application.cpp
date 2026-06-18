#include "Application.h"
#include "services/ClipboardManager.h"
#include "services/GlobalHotkey.h"
#include "ui/ClipboardPanel.h"
#include "ui/CopyPillWidget.h"
#include "ui/QuickActionsPanel.h"
#include "ui/SettingsPanel.h"
#include "settings/SettingsManager.h"

#include <QSystemTrayIcon>
#include <QMenu>
#include <QAction>
#include <QApplication>
#include <QTimer>
#include <QDebug>
#ifdef Q_OS_WIN
#include <Windows.h>
#endif

Application::Application(QObject *parent)
    : QObject(parent)
{
}

Application::~Application() = default;

void Application::initialize()
{
    // 1. Settings
    SettingsManager::instance().load();

    // 2. System tray
    setupSystemTray();

    // 3. Clipboard monitoring
    setupClipboardMonitoring();

    // 4. Global hotkeys (double Ctrl)
    setupGlobalHotkeys();

    qDebug() << "妙贴 初始化完成";
}

// ---- System Tray ----

void Application::setupSystemTray()
{
    m_trayIcon = new QSystemTrayIcon(this);
    m_trayIcon->setIcon(QIcon(":/icons/app.png"));
    m_trayIcon->setToolTip(QStringLiteral("妙贴 - 剪贴板管理器"));

    auto *menu = new QMenu();

    auto *actionClipboard = menu->addAction(QStringLiteral("📋 剪贴板历史"));
    connect(actionClipboard, &QAction::triggered, this, &Application::showClipboardPanel);

    auto *actionQuick = menu->addAction(QStringLiteral("⚡ 快捷操作"));
    connect(actionQuick, &QAction::triggered, this, &Application::toggleQuickActions);

    menu->addSeparator();

    auto *actionSettings = menu->addAction(QStringLiteral("⚙ 设置"));
    connect(actionSettings, &QAction::triggered, this, &Application::showSettings);

    menu->addSeparator();

    auto *actionQuit = menu->addAction(QStringLiteral("退出"));
    connect(actionQuit, &QAction::triggered, qApp, &QApplication::quit);

    m_trayIcon->setContextMenu(menu);
    m_trayIcon->show();
}

// ---- Clipboard ----

void Application::setupClipboardMonitoring()
{
    auto *mgr = ClipboardManager::instance();

    connect(mgr, &ClipboardManager::newItemDetected,
            this, &Application::onNewItemDetected);

    if (SettingsManager::instance().autoStartMonitoring()) {
        mgr->startMonitoring();
    }
}

// ---- Global Hotkeys ----

void Application::setupGlobalHotkeys()
{
    m_globalHotkey = std::make_unique<GlobalHotkey>(this);

    connect(m_globalHotkey.get(), &GlobalHotkey::doubleCtrlDetected,
            this, &Application::onDoubleCtrlTriggered);

    connect(m_globalHotkey.get(), &GlobalHotkey::quickActionsHotkey,
            this, &Application::onQuickActionsHotkey);

    m_globalHotkey->start();
}

// ---- Slots ----

void Application::onDoubleCtrlTriggered()
{
    showClipboardPanel();
}

void Application::onNewItemDetected(const QVariantMap &item)
{
    if (!m_panelShowing) {
        showCopyPill(item);
    }
}

void Application::onCopyPillClicked()
{
    showClipboardPanel();
}

void Application::onQuickActionsHotkey()
{
    toggleQuickActions();
}

// ---- Panel Management ----

void Application::showClipboardPanel()
{
    if (m_panelShowing && m_clipboardPanel && m_clipboardPanel->isVisible()) {
        m_clipboardPanel->raise();
        m_clipboardPanel->activateWindow();
        return;
    }

    m_panelShowing = true;

    m_clipboardPanel = std::make_unique<ClipboardPanel>();

    connect(m_clipboardPanel.get(), &ClipboardPanel::dismissed, this, [this]() {
        QTimer::singleShot(500, this, [this]() {
            m_panelShowing = false;
        });
    });

    connect(m_clipboardPanel.get(), &ClipboardPanel::itemSelected,
            this, [this](const QVariantMap &item) {
        ClipboardManager::instance()->copyToClipboard(item);
        m_clipboardPanel->hidePanel();

        QTimer::singleShot(400, this, [this]() {
            simulatePaste();
            m_panelShowing = false;
        });
    });

    m_clipboardPanel->showPanel();
}

void Application::showCopyPill(const QVariantMap &item)
{
    if (!m_copyPill) {
        m_copyPill = std::make_unique<CopyPillWidget>();
        connect(m_copyPill.get(), &CopyPillWidget::clicked,
                this, &Application::onCopyPillClicked);
    }
    m_copyPill->showWithItem(item);
}

void Application::toggleQuickActions()
{
    if (m_quickActionsPanel && m_quickActionsPanel->isVisible()) {
        m_quickActionsPanel->close();
    } else {
        m_quickActionsPanel = std::make_unique<QuickActionsPanel>();
        m_quickActionsPanel->showPanel();
    }
}

void Application::showSettings()
{
    if (m_settingsPanel && m_settingsPanel->isVisible()) {
        m_settingsPanel->raise();
        m_settingsPanel->activateWindow();
        return;
    }
    m_settingsPanel = std::make_unique<SettingsPanel>();
    m_settingsPanel->show();
}

// ---- Simulate Paste (Ctrl+V) ----

void Application::simulatePaste()
{
#ifdef Q_OS_WIN
    keybd_event(VK_CONTROL, 0x9d, 0, 0);
    keybd_event('V', 0x2f, 0, 0);
    Sleep(50);
    keybd_event('V', 0x2f, KEYEVENTF_KEYUP, 0);
    keybd_event(VK_CONTROL, 0x9d, KEYEVENTF_KEYUP, 0);
#else
    // On non-Windows, use Qt to simulate
    Q_UNUSED(this);
#endif
}
