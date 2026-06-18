#include "SettingsPanel.h"
#include "settings/SettingsManager.h"
#include "design/DesignTokens.h"

#include <QVBoxLayout>
#include <QHBoxLayout>
#include <QLabel>
#include <QPushButton>
#include <QPainter>
#include <QPainterPath>
#include <QGroupBox>

SettingsPanel::SettingsPanel(QWidget *parent)
    : QWidget(parent, Qt::Tool | Qt::FramelessWindowHint | Qt::WindowStaysOnTopHint)
{
    setAttribute(Qt::WA_TranslucentBackground);
    setFixedSize(420, 460);
    setupUi();
    loadSettings();
}

void SettingsPanel::setupUi()
{
    auto *rootLayout = new QVBoxLayout(this);
    rootLayout->setContentsMargins(0, 0, 0, 0);

    auto *container = new QWidget(this);
    container->setObjectName("settingsContainer");

    auto *layout = new QVBoxLayout(container);
    layout->setContentsMargins(24, 24, 24, 24);
    layout->setSpacing(16);

    // Title
    auto *title = new QLabel(QStringLiteral("⚙ 设置"), container);
    title->setStyleSheet(QStringLiteral(
        "color: %1; font-size: 20px; font-weight: 700; background: transparent;"
    ).arg(DesignTokens::Dark::TextPrimary));
    layout->addWidget(title);

    // ---- Clipboard Section ----
    auto *clipGroup = new QGroupBox(QStringLiteral("📋 剪贴板"), container);
    clipGroup->setStyleSheet(QStringLiteral(
        "QGroupBox { color: %1; font-size: 13px; font-weight: 600; border: 1px solid %2;"
        "           border-radius: 10px; margin-top: 12px; padding: 16px 12px 12px; background: %3; }"
        "QGroupBox::title { subcontrol-origin: margin; left: 12px; top: -8px; }"
    ).arg(DesignTokens::Dark::TextPrimary, DesignTokens::Dark::Separator, DesignTokens::Dark::Surface));

    auto *clipLayout = new QVBoxLayout(clipGroup);
    clipLayout->setSpacing(10);

    m_autoMonitorCheck = new QCheckBox(QStringLiteral("启动时自动开始监听剪贴板"), clipGroup);
    m_autoMonitorCheck->setStyleSheet(QStringLiteral("color: %1; background: transparent;").arg(DesignTokens::Dark::TextPrimary));

    auto *maxRow = new QHBoxLayout();
    auto *maxLabel = new QLabel(QStringLiteral("最大历史条数:"), clipGroup);
    maxLabel->setStyleSheet(QStringLiteral("color: %1; background: transparent;").arg(DesignTokens::Dark::TextSecondary));
    m_maxHistorySpin = new QSpinBox(clipGroup);
    m_maxHistorySpin->setRange(50, 2000);
    m_maxHistorySpin->setSingleStep(50);
    m_maxHistorySpin->setStyleSheet(QStringLiteral(
        "QSpinBox { background: %1; color: %2; border: 1px solid %3; border-radius: 6px;"
        "          padding: 4px 8px; font-size: 13px; }"
    ).arg(DesignTokens::Dark::SurfaceSecondary, DesignTokens::Dark::TextPrimary, DesignTokens::Dark::Separator));
    maxRow->addWidget(maxLabel);
    maxRow->addWidget(m_maxHistorySpin);
    maxRow->addStretch();

    clipLayout->addWidget(m_autoMonitorCheck);
    clipLayout->addLayout(maxRow);

    // ---- App Section ----
    auto *appGroup = new QGroupBox(QStringLiteral("⚡ 应用"), container);
    appGroup->setStyleSheet(clipGroup->styleSheet());

    auto *appLayout = new QVBoxLayout(appGroup);
    appLayout->setSpacing(10);

    m_launchAtLoginCheck = new QCheckBox(QStringLiteral("开机自启"), appGroup);
    m_launchAtLoginCheck->setStyleSheet(QStringLiteral("color: %1; background: transparent;").arg(DesignTokens::Dark::TextPrimary));

    m_showTrayIconCheck = new QCheckBox(QStringLiteral("显示系统托盘图标"), appGroup);
    m_showTrayIconCheck->setStyleSheet(QStringLiteral("color: %1; background: transparent;").arg(DesignTokens::Dark::TextPrimary));

    appLayout->addWidget(m_launchAtLoginCheck);
    appLayout->addWidget(m_showTrayIconCheck);

    // ---- Appearance Section ----
    auto *appearGroup = new QGroupBox(QStringLiteral("🎨 外观"), container);
    appearGroup->setStyleSheet(clipGroup->styleSheet());

    auto *appearLayout = new QVBoxLayout(appearGroup);
    appearLayout->setSpacing(10);

    m_useAcrylicCheck = new QCheckBox(QStringLiteral("启用 Acrylic 毛玻璃效果"), appearGroup);
    m_useAcrylicCheck->setStyleSheet(QStringLiteral("color: %1; background: transparent;").arg(DesignTokens::Dark::TextPrimary));

    auto *themeRow = new QHBoxLayout();
    auto *themeLabel = new QLabel(QStringLiteral("主题:"), appearGroup);
    themeLabel->setStyleSheet(QStringLiteral("color: %1; background: transparent;").arg(DesignTokens::Dark::TextSecondary));
    m_themeCombo = new QComboBox(appearGroup);
    m_themeCombo->addItems({QStringLiteral("深色"), QStringLiteral("浅色")});
    m_themeCombo->setStyleSheet(QStringLiteral(
        "QComboBox { background: %1; color: %2; border: 1px solid %3; border-radius: 6px;"
        "          padding: 4px 8px; font-size: 13px; }"
        "QComboBox::drop-down { border: none; }"
    ).arg(DesignTokens::Dark::SurfaceSecondary, DesignTokens::Dark::TextPrimary, DesignTokens::Dark::Separator));
    themeRow->addWidget(themeLabel);
    themeRow->addWidget(m_themeCombo);
    themeRow->addStretch();

    appearLayout->addWidget(m_useAcrylicCheck);
    appearLayout->addLayout(themeRow);

    // ---- Bottom buttons ----
    auto *btnLayout = new QHBoxLayout();
    btnLayout->addStretch();
    auto *saveBtn = new QPushButton(QStringLiteral("保存"), container);
    auto *closeBtn = new QPushButton(QStringLiteral("关闭"), container);

    QString btnStyle = QStringLiteral(
        "QPushButton { background: %1; color: %2; border: none; border-radius: 6px;"
        " padding: 8px 20px; font-size: 13px; }"
        "QPushButton:hover { background: %3; }"
    );
    saveBtn->setStyleSheet(btnStyle.arg(DesignTokens::Dark::Accent, DesignTokens::Dark::TextPrimary, DesignTokens::Dark::AccentHover));
    closeBtn->setStyleSheet(btnStyle.arg(DesignTokens::Dark::SurfaceSecondary, DesignTokens::Dark::TextPrimary, DesignTokens::Dark::Surface));

    btnLayout->addWidget(saveBtn);
    btnLayout->addWidget(closeBtn);

    layout->addWidget(clipGroup);
    layout->addWidget(appGroup);
    layout->addWidget(appearGroup);
    layout->addLayout(btnLayout);
    layout->addStretch();

    rootLayout->addWidget(container);

    connect(saveBtn, &QPushButton::clicked, this, [this]() {
        saveSettings();
        close();
    });
    connect(closeBtn, &QPushButton::clicked, this, &QWidget::close);
}

void SettingsPanel::loadSettings()
{
    auto &s = SettingsManager::instance();
    m_autoMonitorCheck->setChecked(s.autoStartMonitoring());
    m_maxHistorySpin->setValue(s.maxHistoryCount());
    m_launchAtLoginCheck->setChecked(s.launchAtLogin());
    m_showTrayIconCheck->setChecked(s.showTrayIcon());
    m_useAcrylicCheck->setChecked(s.useAcrylic());
    m_themeCombo->setCurrentText(s.theme() == "dark" ? QStringLiteral("深色") : QStringLiteral("浅色"));
}

void SettingsPanel::saveSettings()
{
    auto &s = SettingsManager::instance();
    s.setAutoStartMonitoring(m_autoMonitorCheck->isChecked());
    s.setMaxHistoryCount(m_maxHistorySpin->value());
    s.setLaunchAtLogin(m_launchAtLoginCheck->isChecked());
    s.setShowTrayIcon(m_showTrayIconCheck->isChecked());
    s.setUseAcrylic(m_useAcrylicCheck->isChecked());
    s.setTheme(m_themeCombo->currentText() == QStringLiteral("深色") ? "dark" : "light");
}

void SettingsPanel::paintEvent(QPaintEvent *event)
{
    Q_UNUSED(event);
    QPainter p(this);
    p.setRenderHint(QPainter::Antialiasing);

    QColor bg(DesignTokens::Dark::Background);
    bg.setAlphaF(0.94);
    QPainterPath path;
    path.addRoundedRect(rect(), DesignTokens::RadiusLarge, DesignTokens::RadiusLarge);
    p.fillPath(path, bg);
    p.setPen(QPen(QColor(255, 255, 255, 15), 1));
    p.drawPath(path);
}
