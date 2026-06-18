#include "QuickActionsPanel.h"
#include "tools/CalculatorTool.h"
#include "tools/ColorPickerTool.h"
#include "tools/QRTool.h"
#include "tools/NotesTool.h"
#include "tools/TranslatorTool.h"
#include "design/DesignTokens.h"

#include <QGridLayout>
#include <QLabel>
#include <QScreen>
#include <QGuiApplication>
#include <QPainter>
#include <QPainterPath>
#include <QPropertyAnimation>
#include <QTimer>
#include <QGraphicsDropShadowEffect>

QuickActionsPanel::QuickActionsPanel(QWidget *parent)
    : QWidget(parent, Qt::Tool | Qt::FramelessWindowHint | Qt::WindowStaysOnTopHint)
{
    setAttribute(Qt::WA_TranslucentBackground);
    setAttribute(Qt::WA_ShowWithoutActivating);
    setFixedSize(360, 320);
    setupUi();
}

void QuickActionsPanel::setupUi()
{
    auto *rootLayout = new QVBoxLayout(this);
    rootLayout->setContentsMargins(0, 0, 0, 0);

    m_container = new QWidget(this);
    m_container->setObjectName("qaContainer");

    auto *layout = new QVBoxLayout(m_container);
    layout->setContentsMargins(20, 20, 20, 20);
    layout->setSpacing(16);

    // Title
    auto *title = new QLabel(QStringLiteral("⚡ 快捷操作"), m_container);
    title->setStyleSheet(QStringLiteral(
        "color: %1; font-size: 18px; font-weight: 700; background: transparent;"
    ).arg(DesignTokens::Dark::TextPrimary));
    layout->addWidget(title);

    // Tool grid
    auto *grid = new QGridLayout();
    grid->setSpacing(10);

    struct ToolInfo {
        QString name;
        QString icon;
        QString desc;
    };
    QList<ToolInfo> tools = {
        {QStringLiteral("calculator"), QStringLiteral("🔢"), QStringLiteral("计算器")},
        {QStringLiteral("colorpicker"), QStringLiteral("🎨"), QStringLiteral("取色器")},
        {QStringLiteral("qr"), QStringLiteral("📱"), QStringLiteral("二维码")},
        {QStringLiteral("notes"), QStringLiteral("📝"), QStringLiteral("便签")},
        {QStringLiteral("translator"), QStringLiteral("🌐"), QStringLiteral("翻译")},
    };

    for (int i = 0; i < tools.size(); ++i) {
        auto *btn = new QPushButton(m_container);
        btn->setFixedSize(150, 72);
        btn->setCursor(Qt::PointingHandCursor);
        btn->setText(tools[i].icon + "\n" + tools[i].desc);
        btn->setStyleSheet(QStringLiteral(
            "QPushButton {"
            "  background: %1;"
            "  color: %2;"
            "  border: 1px solid %3;"
            "  border-radius: %4px;"
            "  font-size: 22px;"
            "  text-align: center;"
            "  padding: 8px;"
            "}"
            "QPushButton:hover {"
            "  background: %5;"
            "  border-color: %6;"
            "}"
        ).arg(DesignTokens::Dark::Surface,
              DesignTokens::Dark::TextPrimary,
              DesignTokens::Dark::Separator,
              QString::number(DesignTokens::RadiusMedium),
              DesignTokens::Dark::SurfaceSecondary,
              DesignTokens::Dark::Accent));

        QString toolName = tools[i].name;
        connect(btn, &QPushButton::clicked, this, [this, toolName]() {
            openTool(toolName);
        });

        grid->addWidget(btn, i / 2, i % 2);
    }

    layout->addLayout(grid);
    layout->addStretch();

    rootLayout->addWidget(m_container);
}

void QuickActionsPanel::openTool(const QString &toolName)
{
    if (toolName == "calculator") {
        auto *tool = new CalculatorTool();
        tool->show();
    } else if (toolName == "colorpicker") {
        auto *tool = new ColorPickerTool();
        tool->show();
    } else if (toolName == "qr") {
        auto *tool = new QRTool();
        tool->show();
    } else if (toolName == "notes") {
        auto *tool = new NotesTool();
        tool->show();
    } else if (toolName == "translator") {
        auto *tool = new TranslatorTool();
        tool->show();
    }
}

void QuickActionsPanel::showPanel()
{
    QScreen *screen = QGuiApplication::primaryScreen();
    QRect screenRect = screen->availableGeometry();
    move((screenRect.width() - width()) / 2,
         (screenRect.height() - height()) / 2 - 40);

    show();
    raise();
}

void QuickActionsPanel::paintEvent(QPaintEvent *event)
{
    Q_UNUSED(event);
    QPainter p(this);
    p.setRenderHint(QPainter::Antialiasing);

    QColor bg(DesignTokens::Dark::Background);
    bg.setAlphaF(0.92);

    QPainterPath path;
    path.addRoundedRect(rect(), DesignTokens::RadiusLarge, DesignTokens::RadiusLarge);

    p.fillPath(path, bg);
    p.setPen(QPen(QColor(255, 255, 255, 15), 1));
    p.drawPath(path);
}

bool QuickActionsPanel::event(QEvent *event)
{
    if (event->type() == QEvent::WindowDeactivate) {
        QTimer::singleShot(100, this, [this]() {
            if (!isActiveWindow() && isVisible()) {
                close();
            }
        });
    }
    return QWidget::event(event);
}
