#include "ClipboardCard.h"
#include "design/DesignTokens.h"
#include "services/SearchService.h"

#include <QHBoxLayout>
#include <QVBoxLayout>
#include <QMouseEvent>
#include <QPainter>
#include <QDateTime>

ClipboardCard::ClipboardCard(const ClipboardItem &item, QWidget *parent)
    : QWidget(parent)
    , m_item(item)
{
    setupUi();
}

void ClipboardCard::setupUi()
{
    setFixedHeight(DesignTokens::CardHeight);
    setCursor(Qt::PointingHandCursor);

    auto *mainLayout = new QHBoxLayout(this);
    mainLayout->setContentsMargins(12, 4, 8, 4);
    mainLayout->setSpacing(10);

    // Left: type icon
    m_typeIcon = new QLabel(this);
    m_typeIcon->setFixedSize(32, 32);
    m_typeIcon->setAlignment(Qt::AlignCenter);
    m_typeIcon->setStyleSheet(QStringLiteral(
        "background: %1; border-radius: 8px; font-size: 14px; color: %2;"
    ).arg(DesignTokens::Dark::SurfaceSecondary, DesignTokens::Dark::TextPrimary));

    // Center: content + source
    auto *centerLayout = new QVBoxLayout();
    centerLayout->setSpacing(2);

    m_contentLabel = new QLabel(this);
    m_contentLabel->setStyleSheet(QStringLiteral(
        "color: %1; font-size: 13px; font-weight: 500;"
    ).arg(DesignTokens::Dark::TextPrimary));
    m_contentLabel->setTextFormat(Qt::RichText);

    auto *bottomRow = new QHBoxLayout();
    bottomRow->setSpacing(8);

    m_sourceLabel = new QLabel(this);
    m_sourceLabel->setStyleSheet(QStringLiteral(
        "color: %1; font-size: 11px;"
    ).arg(DesignTokens::Dark::TextTertiary));

    m_timeLabel = new QLabel(this);
    m_timeLabel->setStyleSheet(QStringLiteral(
        "color: %1; font-size: 11px;"
    ).arg(DesignTokens::Dark::TextTertiary));

    bottomRow->addWidget(m_sourceLabel);
    bottomRow->addStretch();
    bottomRow->addWidget(m_timeLabel);

    centerLayout->addWidget(m_contentLabel);
    centerLayout->addLayout(bottomRow);

    // Right: shortcut label + delete
    m_shortcutLabel = new QLabel(this);
    m_shortcutLabel->setFixedWidth(24);
    m_shortcutLabel->setAlignment(Qt::AlignCenter);
    m_shortcutLabel->setStyleSheet(QStringLiteral(
        "color: %1; font-size: 11px; background: %2; border-radius: 4px; padding: 2px 4px;"
    ).arg(DesignTokens::Dark::TextTertiary, DesignTokens::Dark::SurfaceSecondary));

    m_deleteButton = new QPushButton(QStringLiteral("✕"), this);
    m_deleteButton->setFixedSize(22, 22);
    m_deleteButton->setCursor(Qt::PointingHandCursor);
    m_deleteButton->setStyleSheet(QStringLiteral(
        "QPushButton { color: %1; background: transparent; border: none; font-size: 12px; border-radius: 4px; }"
        "QPushButton:hover { background: %2; color: %3; }"
    ).arg(DesignTokens::Dark::TextTertiary, DesignTokens::Dark::Danger, DesignTokens::Dark::TextPrimary));
    m_deleteButton->hide();

    connect(m_deleteButton, &QPushButton::clicked, this, [this]() {
        emit deleteRequested(m_item.id);
    });

    mainLayout->addWidget(m_typeIcon);
    mainLayout->addLayout(centerLayout, 1);
    mainLayout->addWidget(m_shortcutLabel);
    mainLayout->addWidget(m_deleteButton);

    setItem(m_item);
}

void ClipboardCard::setItem(const ClipboardItem &item)
{
    m_item = item;

    // Type icon
    m_typeIcon->setText(ClipboardContentType::iconText(item.type));

    // Content preview (single line)
    QString text = item.previewLine().replace('\n', ' ');
    if (text.length() > 80) text = text.left(80) + QStringLiteral("...");
    m_contentLabel->setText(text.toHtmlEscaped());

    // Source
    if (!item.sourceAppBundleId.isEmpty()) {
        m_sourceLabel->setText(item.sourceAppBundleId);
    } else {
        m_sourceLabel->setText(ClipboardContentType::label(item.type));
    }

    // Time
    QDateTime now = QDateTime::currentDateTime();
    auto secs = item.timestamp.secsTo(now);
    if (secs < 60) {
        m_timeLabel->setText(QStringLiteral("刚刚"));
    } else if (secs < 3600) {
        m_timeLabel->setText(QStringLiteral("%1 分钟前").arg(secs / 60));
    } else if (secs < 86400) {
        m_timeLabel->setText(QStringLiteral("%1 小时前").arg(secs / 3600));
    } else {
        m_timeLabel->setText(item.timestamp.toString("MM-dd HH:mm"));
    }
}

void ClipboardCard::setSelected(bool selected)
{
    m_selected = selected;
    update();
}

void ClipboardCard::setHighlightQuery(const QString &query)
{
    m_highlightQuery = query;
    if (!query.isEmpty()) {
        QString text = m_item.previewLine().replace('\n', ' ');
        if (text.length() > 80) text = text.left(80) + QStringLiteral("...");
        m_contentLabel->setText(SearchService::highlightMatches(text, query));
    } else {
        setItem(m_item);
    }
}

void ClipboardCard::updateShortcutLabel()
{
    if (m_index >= 0 && m_index < 9) {
        m_shortcutLabel->setText(QStringLiteral("⌘%1").arg(m_index + 1));
        m_shortcutLabel->show();
    } else {
        m_shortcutLabel->hide();
    }
}

void ClipboardCard::mousePressEvent(QMouseEvent *event)
{
    if (event->button() == Qt::LeftButton) {
        emit clicked();
    }
    QWidget::mousePressEvent(event);
}

void ClipboardCard::enterEvent(QEnterEvent *event)
{
    m_hovered = true;
    m_deleteButton->show();
    update();
    QWidget::enterEvent(event);
}

void ClipboardCard::leaveEvent(QEvent *event)
{
    m_hovered = false;
    m_deleteButton->hide();
    update();
    QWidget::leaveEvent(event);
}

void ClipboardCard::paintEvent(QPaintEvent *event)
{
    Q_UNUSED(event);
    QPainter p(this);
    p.setRenderHint(QPainter::Antialiasing);

    QColor bg;
    if (m_selected) {
        bg = QColor(DesignTokens::Dark::Accent);
        bg.setAlpha(40);
    } else if (m_hovered) {
        bg = QColor(DesignTokens::Dark::SurfaceSecondary);
    } else {
        bg = Qt::transparent;
    }

    if (m_selected) {
        // Left accent bar
        p.fillRect(0, 4, 3, height() - 8, QColor(DesignTokens::Dark::Accent));
    }

    p.fillRect(QRect(0, 0, width(), height()), bg);

    // Bottom separator
    p.setPen(QColor(DesignTokens::Dark::Separator));
    p.drawLine(12, height() - 1, width() - 12, height() - 1);
}

void ClipboardCard::resizeEvent(QResizeEvent *event)
{
    QWidget::resizeEvent(event);
}
