#include "AddressMapPreview.h"
#include "design/DesignTokens.h"

#include <QVBoxLayout>

AddressMapPreview::AddressMapPreview(QWidget *parent)
    : QWidget(parent)
{
    setupUi();
}

void AddressMapPreview::setupUi()
{
    auto *layout = new QVBoxLayout(this);
    layout->setContentsMargins(0, 0, 0, 0);
    layout->setSpacing(8);

    // Placeholder for map (in production, use QWebEngineView with OpenStreetMap)
    m_mapPlaceholder = new QLabel(this);
    m_mapPlaceholder->setAlignment(Qt::AlignCenter);
    m_mapPlaceholder->setMinimumHeight(180);
    m_mapPlaceholder->setStyleSheet(QStringLiteral(
        "background: %1; border-radius: %2px; font-size: 40px;"
    ).arg(DesignTokens::Dark::Surface, QString::number(DesignTokens::RadiusMedium)));
    m_mapPlaceholder->setText(QStringLiteral("🗺️"));

    // Address text
    m_addressLabel = new QLabel(this);
    m_addressLabel->setWordWrap(true);
    m_addressLabel->setStyleSheet(QStringLiteral(
        "color: %1; font-size: 13px; padding: 12px 16px; background: %2; border-radius: %3px;"
    ).arg(DesignTokens::Dark::TextSecondary,
          DesignTokens::Dark::SurfaceSecondary,
          QString::number(DesignTokens::RadiusSmall)));

    layout->addWidget(m_mapPlaceholder);
    layout->addWidget(m_addressLabel);
    layout->addStretch();
}

void AddressMapPreview::setAddress(const QString &address)
{
    m_addressLabel->setText(QStringLiteral("📍 ") + address);
}

void AddressMapPreview::clear()
{
    m_addressLabel->clear();
}
