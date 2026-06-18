#pragma once

#include <QObject>
#include <QSettings>

/// Application-wide settings, persisted via QSettings (registry on Windows)
class SettingsManager : public QObject
{
    Q_OBJECT

public:
    static SettingsManager &instance();

    void load();
    void save();

    // --- Clipboard ---
    bool autoStartMonitoring() const { return m_autoStartMonitoring; }
    void setAutoStartMonitoring(bool v);

    int maxHistoryCount() const { return m_maxHistoryCount; }
    void setMaxHistoryCount(int v);

    // --- App ---
    bool launchAtLogin() const { return m_launchAtLogin; }
    void setLaunchAtLogin(bool v);

    bool showTrayIcon() const { return m_showTrayIcon; }
    void setShowTrayIcon(bool v);

    // --- Appearance ---
    bool useAcrylic() const { return m_useAcrylic; }
    void setUseAcrylic(bool v);

    QString theme() const { return m_theme; }
    void setTheme(const QString &v);

signals:
    void autoStartMonitoringChanged(bool);
    void maxHistoryCountChanged(int);
    void launchAtLoginChanged(bool);
    void showTrayIconChanged(bool);
    void appearanceChanged();

private:
    SettingsManager();
    QSettings m_settings;

    bool m_autoStartMonitoring = true;
    int m_maxHistoryCount = 500;
    bool m_launchAtLogin = false;
    bool m_showTrayIcon = true;
    bool m_useAcrylic = true;
    QString m_theme = QStringLiteral("dark");
};
