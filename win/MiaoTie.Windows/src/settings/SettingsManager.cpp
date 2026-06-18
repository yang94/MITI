#include "SettingsManager.h"
#include <QApplication>

SettingsManager &SettingsManager::instance()
{
    static SettingsManager s;
    return s;
}

SettingsManager::SettingsManager()
    : QObject(nullptr)
    , m_settings(QApplication::organizationName(), QApplication::applicationName())
{
}

void SettingsManager::load()
{
    m_autoStartMonitoring = m_settings.value("clipboard/autoStart", true).toBool();
    m_maxHistoryCount = m_settings.value("clipboard/maxHistory", 500).toInt();
    m_launchAtLogin = m_settings.value("app/launchAtLogin", false).toBool();
    m_showTrayIcon = m_settings.value("app/showTrayIcon", true).toBool();
    m_useAcrylic = m_settings.value("appearance/useAcrylic", true).toBool();
    m_theme = m_settings.value("appearance/theme", "dark").toString();
}

void SettingsManager::save()
{
    m_settings.setValue("clipboard/autoStart", m_autoStartMonitoring);
    m_settings.setValue("clipboard/maxHistory", m_maxHistoryCount);
    m_settings.setValue("app/launchAtLogin", m_launchAtLogin);
    m_settings.setValue("app/showTrayIcon", m_showTrayIcon);
    m_settings.setValue("appearance/useAcrylic", m_useAcrylic);
    m_settings.setValue("appearance/theme", m_theme);
    m_settings.sync();
}

void SettingsManager::setAutoStartMonitoring(bool v) {
    if (m_autoStartMonitoring != v) {
        m_autoStartMonitoring = v;
        save();
        emit autoStartMonitoringChanged(v);
    }
}

void SettingsManager::setMaxHistoryCount(int v) {
    if (m_maxHistoryCount != v) {
        m_maxHistoryCount = v;
        save();
        emit maxHistoryCountChanged(v);
    }
}

void SettingsManager::setLaunchAtLogin(bool v) {
    if (m_launchAtLogin != v) {
        m_launchAtLogin = v;
        save();
        emit launchAtLoginChanged(v);
    }
}

void SettingsManager::setShowTrayIcon(bool v) {
    if (m_showTrayIcon != v) {
        m_showTrayIcon = v;
        save();
        emit showTrayIconChanged(v);
    }
}

void SettingsManager::setUseAcrylic(bool v) {
    if (m_useAcrylic != v) {
        m_useAcrylic = v;
        save();
        emit appearanceChanged();
    }
}

void SettingsManager::setTheme(const QString &v) {
    if (m_theme != v) {
        m_theme = v;
        save();
        emit appearanceChanged();
    }
}
