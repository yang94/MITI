#include "ColorPickerTool.h"
#include "design/DesignTokens.h"

#include <QVBoxLayout>
#include <QPushButton>
#include <QClipboard>
#include <QApplication>
#include <QScreen>
#include <QGuiApplication>
#include <QPixmap>
#include <QCursor>

ColorPickerTool::ColorPickerTool(QWidget *parent)
    : QDialog(parent, Qt::Tool | Qt::WindowStaysOnTopHint)
{
    setWindowTitle(QStringLiteral("🎨 取色器"));
    setFixedSize(300, 260);
    setStyleSheet(QStringLiteral("background: %1;").arg(DesignTokens::Dark::Background));

    auto *layout = new QVBoxLayout(this);
    layout->setContentsMargins(16, 16, 16, 16);
    layout->setSpacing(12);

    m_instruction = new QLabel(QStringLiteral("点击「开始取色」，然后\n在屏幕上点击任意位置"), this);
    m_instruction->setAlignment(Qt::AlignCenter);
    m_instruction->setStyleSheet(QStringLiteral(
        "color: %1; font-size: 13px; background: %2; border-radius: 8px; padding: 12px;"
    ).arg(DesignTokens::Dark::TextSecondary, DesignTokens::Dark::Surface));

    m_colorPreview = new QLabel(this);
    m_colorPreview->setFixedSize(80, 80);
    m_colorPreview->setAlignment(Qt::AlignCenter);
    m_colorPreview->setStyleSheet(QStringLiteral(
        "background: #666; border-radius: 12px; border: 2px solid %1;"
    ).arg(DesignTokens::Dark::Separator));

    m_hexLabel = new QLabel(QStringLiteral("#000000"), this);
    m_hexLabel->setAlignment(Qt::AlignCenter);
    m_hexLabel->setStyleSheet(QStringLiteral(
        "color: %1; font-size: 20px; font-weight: 700;"
        "font-family: '%2'; background: transparent;"
    ).arg(DesignTokens::Dark::TextPrimary, DesignTokens::FontFamilyMono));

    m_rgbLabel = new QLabel(QStringLiteral("rgb(0, 0, 0)"), this);
    m_rgbLabel->setAlignment(Qt::AlignCenter);
    m_rgbLabel->setStyleSheet(QStringLiteral(
        "color: %1; font-size: 13px; background: transparent;"
    ).arg(DesignTokens::Dark::TextSecondary));

    auto *btnLayout = new QHBoxLayout();
    auto *pickBtn = new QPushButton(QStringLiteral("开始取色"), this);
    auto *copyBtn = new QPushButton(QStringLiteral("复制 Hex"), this);

    QString btnStyle = QStringLiteral(
        "QPushButton { background: %1; color: %2; border: none; border-radius: 6px;"
        " padding: 8px 16px; font-size: 13px; }"
        "QPushButton:hover { background: %3; }"
    );
    pickBtn->setStyleSheet(btnStyle.arg(DesignTokens::Dark::Accent, DesignTokens::Dark::TextPrimary, DesignTokens::Dark::AccentHover));
    copyBtn->setStyleSheet(btnStyle.arg(DesignTokens::Dark::SurfaceSecondary, DesignTokens::Dark::TextPrimary, DesignTokens::Dark::Surface));

    btnLayout->addWidget(pickBtn);
    btnLayout->addWidget(copyBtn);

    layout->addWidget(m_instruction);
    layout->addWidget(m_colorPreview, 0, Qt::AlignCenter);
    layout->addWidget(m_hexLabel);
    layout->addWidget(m_rgbLabel);
    layout->addLayout(btnLayout);
    layout->addStretch();

    connect(pickBtn, &QPushButton::clicked, this, [this]() {
        m_picking = true;
        m_instruction->setText(QStringLiteral("正在取色...\n请在屏幕上点击"));
        setCursor(Qt::CrossCursor);
        grabMouse();
    });

    connect(copyBtn, &QPushButton::clicked, this, [this]() {
        QApplication::clipboard()->setText(m_hexLabel->text());
    });
}

void ColorPickerTool::mousePressEvent(QMouseEvent *event)
{
    if (m_picking) {
        pickColor();
        m_picking = false;
        releaseMouse();
        setCursor(Qt::ArrowCursor);
    }
    QDialog::mousePressEvent(event);
}

void ColorPickerTool::mouseMoveEvent(QMouseEvent *) {}
void ColorPickerTool::mouseReleaseEvent(QMouseEvent *) {}

void ColorPickerTool::pickColor()
{
    QPoint pos = QCursor::pos();
    QScreen *screen = QGuiApplication::screenAt(pos);
    if (!screen) screen = QGuiApplication::primaryScreen();

    QPixmap pix = screen->grabWindow(0, pos.x(), pos.y(), 1, 1);
    QImage img = pix.toImage();
    QColor color = img.pixel(0, 0);

    displayColor(color);
    m_instruction->setText(QStringLiteral("已取色！点击「开始取色」再次操作"));
}

void ColorPickerTool::displayColor(const QColor &color)
{
    m_currentColor = color;
    m_colorPreview->setStyleSheet(QStringLiteral(
        "background: %1; border-radius: 12px; border: 2px solid %2;"
    ).arg(color.name(), DesignTokens::Dark::Separator));

    m_hexLabel->setText(color.name().toUpper());

    m_rgbLabel->setText(QStringLiteral("rgb(%1, %2, %3)")
        .arg(color.red()).arg(color.green()).arg(color.blue()));

    // Also copy automatically
    QApplication::clipboard()->setText(color.name().toUpper());
}
