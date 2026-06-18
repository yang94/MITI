#include "ImagePreview.h"
#include "design/DesignTokens.h"

#include <QVBoxLayout>
#include <QHBoxLayout>
#include <QScrollArea>

ImagePreview::ImagePreview(QWidget *parent)
    : QWidget(parent)
{
    setupUi();
}

void ImagePreview::setupUi()
{
    auto *layout = new QVBoxLayout(this);
    layout->setContentsMargins(0, 0, 0, 0);
    layout->setSpacing(0);

    setStyleSheet(QStringLiteral("background: transparent;"));

    // Scrollable image area
    auto *scrollArea = new QScrollArea(this);
    scrollArea->setWidgetResizable(true);
    scrollArea->setFrameShape(QFrame::NoFrame);
    scrollArea->setStyleSheet(QStringLiteral(
        "QScrollArea { background: %1; border-radius: %2px; }"
    ).arg(DesignTokens::Dark::Surface, QString::number(DesignTokens::RadiusMedium)));

    m_imageLabel = new QLabel(scrollArea);
    m_imageLabel->setAlignment(Qt::AlignCenter);
    m_imageLabel->setSizePolicy(QSizePolicy::Expanding, QSizePolicy::Expanding);
    m_imageLabel->setStyleSheet(QStringLiteral("background: transparent;"));

    scrollArea->setWidget(m_imageLabel);

    // Info panel at bottom
    m_infoPanel = new QWidget(this);
    m_infoPanel->setFixedHeight(52);
    m_infoPanel->setStyleSheet(QStringLiteral(
        "background: %1; border-top: 1px solid %2;"
    ).arg(DesignTokens::Dark::SurfaceSecondary, DesignTokens::Dark::Separator));

    auto *infoLayout = new QHBoxLayout(m_infoPanel);
    infoLayout->setContentsMargins(16, 8, 16, 8);

    m_infoLabel = new QLabel(m_infoPanel);
    m_infoLabel->setStyleSheet(QStringLiteral(
        "color: %1; font-size: 12px; border: none; background: transparent;"
    ).arg(DesignTokens::Dark::TextSecondary));

    m_sizeLabel = new QLabel(m_infoPanel);
    m_sizeLabel->setStyleSheet(QStringLiteral(
        "color: %1; font-size: 12px; border: none; background: transparent;"
    ).arg(DesignTokens::Dark::TextTertiary));

    infoLayout->addWidget(m_infoLabel);
    infoLayout->addStretch();
    infoLayout->addWidget(m_sizeLabel);

    layout->addWidget(scrollArea, 1);
    layout->addWidget(m_infoPanel);
}

void ImagePreview::setImage(const QByteArray &data)
{
    QImage img;
    if (!img.loadFromData(data)) {
        m_imageLabel->setText(QStringLiteral("无法加载图片"));
        return;
    }
    setImage(img);
}

void ImagePreview::setImagePath(const QString &path)
{
    QImage img(path);
    if (img.isNull()) {
        m_imageLabel->setText(QStringLiteral("无法加载图片"));
        return;
    }
    setImage(img);
}

void ImagePreview::setImage(const QImage &src)
{
    // Scale to fit while maintaining aspect ratio
    QImage img = src;
    QSize maxSize(width() - 40, height() - 80);
    if (img.width() > maxSize.width() || img.height() > maxSize.height()) {
        img = img.scaled(maxSize, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    }

    m_imageLabel->setPixmap(QPixmap::fromImage(img));
    m_infoLabel->setText(QStringLiteral("图片"));
    m_sizeLabel->setText(QStringLiteral("%1 × %2").arg(src.width()).arg(src.height()));
}

void ImagePreview::clear()
{
    m_imageLabel->clear();
    m_infoLabel->clear();
    m_sizeLabel->clear();
}
