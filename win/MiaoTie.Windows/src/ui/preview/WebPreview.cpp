#include "WebPreview.h"
#include "design/DesignTokens.h"

#include <QHBoxLayout>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QRegularExpression>

WebPreview::WebPreview(QWidget *parent)
    : QWidget(parent)
{
    setupUi();
}

void WebPreview::setupUi()
{
    auto *layout = new QVBoxLayout(this);
    layout->setContentsMargins(20, 20, 20, 20);
    layout->setSpacing(12);

    setStyleSheet(QStringLiteral(
        "background: %1; border-radius: %2px;"
    ).arg(DesignTokens::Dark::Surface, QString::number(DesignTokens::RadiusMedium)));

    // URL icon + title row
    auto *topRow = new QHBoxLayout();
    topRow->setSpacing(12);

    m_iconLabel = new QLabel(this);
    m_iconLabel->setFixedSize(48, 48);
    m_iconLabel->setAlignment(Qt::AlignCenter);
    m_iconLabel->setStyleSheet(QStringLiteral(
        "background: %1; border-radius: 12px; font-size: 20px;"
    ).arg(DesignTokens::Dark::SurfaceSecondary));
    m_iconLabel->setText(QStringLiteral("🌐"));

    auto *titleBox = new QVBoxLayout();
    titleBox->setSpacing(4);

    m_titleLabel = new QLabel(this);
    m_titleLabel->setWordWrap(true);
    m_titleLabel->setStyleSheet(QStringLiteral(
        "color: %1; font-size: 16px; font-weight: 600; background: transparent;"
    ).arg(DesignTokens::Dark::TextPrimary));
    m_titleLabel->setText(QStringLiteral("网页预览"));

    m_urlLabel = new QLabel(this);
    m_urlLabel->setWordWrap(true);
    m_urlLabel->setStyleSheet(QStringLiteral(
        "color: %1; font-size: 11px; background: transparent;"
    ).arg(DesignTokens::Dark::Accent));

    titleBox->addWidget(m_titleLabel);
    titleBox->addWidget(m_urlLabel);

    topRow->addWidget(m_iconLabel);
    topRow->addLayout(titleBox, 1);

    // Description
    m_descLabel = new QLabel(this);
    m_descLabel->setWordWrap(true);
    m_descLabel->setStyleSheet(QStringLiteral(
        "color: %1; font-size: 13px; line-height: 1.5; background: transparent;"
    ).arg(DesignTokens::Dark::TextSecondary));

    layout->addLayout(topRow);
    layout->addWidget(m_descLabel);
    layout->addStretch();
}

void WebPreview::setUrl(const QString &url)
{
    m_urlLabel->setText(url);
    m_titleLabel->setText(QStringLiteral("网页链接"));
    m_descLabel->setText(QStringLiteral("按 Enter 粘贴到浏览器\n或直接粘贴到当前应用中"));
    m_iconLabel->setText(QStringLiteral("🔗"));

    // Try to fetch metadata
    fetchMetadata(url);
}

void WebPreview::clear()
{
    m_titleLabel->clear();
    m_urlLabel->clear();
    m_descLabel->clear();
}

void WebPreview::fetchMetadata(const QString &url)
{
    auto *mgr = new QNetworkAccessManager(this);
    QNetworkRequest request(QUrl{url});
    request.setHeader(QNetworkRequest::UserAgentHeader,
                      QStringLiteral("Mozilla/5.0 (compatible; MiaoTie/1.0)"));

    auto *reply = mgr->get(request);
    connect(reply, &QNetworkReply::finished, this, [this, reply, mgr]() {
        reply->deleteLater();
        mgr->deleteLater();
        if (reply->error() != QNetworkReply::NoError) return;

        QString html = QString::fromUtf8(reply->readAll());
        // Extract <title>
        QRegularExpression titleRe(R"(<title[^>]*>([^<]+)</title>)", QRegularExpression::CaseInsensitiveOption);
        auto titleMatch = titleRe.match(html);
        if (titleMatch.hasMatch()) {
            m_titleLabel->setText(titleMatch.captured(1).trimmed());
        }

        // Extract meta description
        QRegularExpression descRe(R"(<meta[^>]+name="description"[^>]+content="([^"]+))",
                                   QRegularExpression::CaseInsensitiveOption);
        auto descMatch = descRe.match(html);
        if (descMatch.hasMatch()) {
            m_descLabel->setText(descMatch.captured(1).trimmed());
        }
    });
}
