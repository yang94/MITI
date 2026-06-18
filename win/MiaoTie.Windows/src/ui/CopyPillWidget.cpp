#include "CopyPillWidget.h"
#include "design/DesignTokens.h"
#include "models/ClipboardContentType.h"

#include <QHBoxLayout>
#include <QScreen>
#include <QGuiApplication>
#include <QPainter>
#include <QPainterPath>

CopyPillWidget::CopyPillWidget(QWidget *parent)
    : QWidget(parent, Qt::Tool | Qt::FramelessWindowHint | Qt::WindowStaysOnTopHint)
{
    setAttribute(Qt::WA_TranslucentBackground);
    setAttribute(Qt::WA_ShowWithoutActivating);
    setFixedSize(320, 56);
    setupUi();
    hide();

    m_autoHideTimer = new QTimer(this);
    m_autoHideTimer->setSingleShot(true);
    m_autoHideTimer->setInterval(2500);
    connect(m_autoHideTimer, &QTimer::timeout, this, &CopyPillWidget::animateOut);
}

void CopyPillWidget::setupUi()
{
    auto *layout = new QHBoxLayout(this);
    layout->setContentsMargins(16, 10, 16, 10);
    layout->setSpacing(10);

    m_iconLabel = new QLabel(this);
    m_iconLabel->setFixedSize(32, 32);
    m_iconLabel->setAlignment(Qt::AlignCenter);
    m_iconLabel->setStyleSheet(QStringLiteral(
        "background: %1; border-radius: 8px; font-size: 16px;"
    ).arg(DesignTokens::Dark::SurfaceSecondary));

    auto *textLayout = new QVBoxLayout();
    textLayout->setSpacing(1);

    m_textLabel = new QLabel(this);
    m_textLabel->setStyleSheet(QStringLiteral(
        "color: %1; font-size: 13px; font-weight: 500; background: transparent;"
    ).arg(DesignTokens::Dark::TextPrimary));

    m_sourceLabel = new QLabel(this);
    m_sourceLabel->setStyleSheet(QStringLiteral(
        "color: %1; font-size: 11px; background: transparent;"
    ).arg(DesignTokens::Dark::TextTertiary));

    textLayout->addWidget(m_textLabel);
    textLayout->addWidget(m_sourceLabel);

    layout->addWidget(m_iconLabel);
    layout->addLayout(textLayout, 1);
}

void CopyPillWidget::showWithItem(const QVariantMap &item)
{
    int typeVal = item["type"].toInt();
    auto cat = static_cast<ContentCategory>(typeVal);
    m_iconLabel->setText(ClipboardContentType::iconText(cat));

    QString content = item["content"].toString();
    if (content.length() > 40) content = content.left(40) + QStringLiteral("...");
    m_textLabel->setText(content);

    QString source = item["sourceApp"].toString();
    if (source.isEmpty()) {
        m_sourceLabel->setText(QStringLiteral("已复制到剪贴板"));
    } else {
        m_sourceLabel->setText(QStringLiteral("来自 ") + source);
    }

    // Position at top center
    QScreen *screen = QGuiApplication::primaryScreen();
    QRect screenRect = screen->availableGeometry();
    move((screenRect.width() - width()) / 2, 60);

    m_dismissing = false;
    animateIn();

    m_autoHideTimer->start();
}

void CopyPillWidget::dismiss(bool animated)
{
    if (animated) {
        animateOut();
    } else {
        hide();
    }
}

void CopyPillWidget::animateIn()
{
    show();
    setWindowOpacity(0.0);
    raise();

    m_fadeAnim = new QPropertyAnimation(this, "opacity", this);
    m_fadeAnim->setDuration(DesignTokens::AnimDurationNormal);
    m_fadeAnim->setStartValue(0.0);
    m_fadeAnim->setEndValue(1.0);
    m_fadeAnim->setEasingCurve(QEasingCurve::OutCubic);
    m_fadeAnim->start(QAbstractAnimation::DeleteWhenStopped);
}

void CopyPillWidget::animateOut()
{
    if (m_dismissing) return;
    m_dismissing = true;

    m_fadeAnim = new QPropertyAnimation(this, "opacity", this);
    m_fadeAnim->setDuration(DesignTokens::AnimDurationSlow);
    m_fadeAnim->setStartValue(windowOpacity());
    m_fadeAnim->setEndValue(0.0);
    m_fadeAnim->setEasingCurve(QEasingCurve::InCubic);
    connect(m_fadeAnim, &QPropertyAnimation::finished, this, &QWidget::hide);
    m_fadeAnim->start(QAbstractAnimation::DeleteWhenStopped);
}

void CopyPillWidget::mousePressEvent(QMouseEvent *event)
{
    Q_UNUSED(event);
    dismiss(true);
    emit clicked();
}

void CopyPillWidget::paintEvent(QPaintEvent *event)
{
    Q_UNUSED(event);
    QPainter p(this);
    p.setRenderHint(QPainter::Antialiasing);

    // Glass background
    QColor glassBg(DesignTokens::Dark::SurfaceSecondary);
    glassBg.setAlphaF(0.85);

    QPainterPath path;
    path.addRoundedRect(rect(), DesignTokens::RadiusLarge, DesignTokens::RadiusLarge);

    // Drop shadow
    QColor shadow(0, 0, 0, 60);
    p.fillPath(path.translated(0, 2), shadow);

    p.fillPath(path, glassBg);

    // Subtle border
    p.setPen(QPen(QColor(255, 255, 255, 20), 1));
    p.drawPath(path);
}
