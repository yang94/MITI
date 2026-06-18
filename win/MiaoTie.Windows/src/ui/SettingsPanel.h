#pragma once

#include <QWidget>
#include <QCheckBox>
#include <QSpinBox>
#include <QComboBox>

/// Settings panel window
class SettingsPanel : public QWidget
{
    Q_OBJECT

public:
    explicit SettingsPanel(QWidget *parent = nullptr);

protected:
    void paintEvent(QPaintEvent *event) override;

private:
    void setupUi();
    void loadSettings();
    void saveSettings();

    QCheckBox *m_autoMonitorCheck = nullptr;
    QCheckBox *m_launchAtLoginCheck = nullptr;
    QCheckBox *m_showTrayIconCheck = nullptr;
    QCheckBox *m_useAcrylicCheck = nullptr;
    QSpinBox *m_maxHistorySpin = nullptr;
    QComboBox *m_themeCombo = nullptr;
};
