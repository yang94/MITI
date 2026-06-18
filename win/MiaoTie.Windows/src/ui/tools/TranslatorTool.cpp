#include "TranslatorTool.h"
#include "design/DesignTokens.h"

#include <QVBoxLayout>
#include <QHBoxLayout>
#include <QPushButton>
#include <QComboBox>
#include <QClipboard>
#include <QApplication>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QUrlQuery>
#include <QJsonDocument>
#include <QJsonObject>

TranslatorTool::TranslatorTool(QWidget *parent)
    : QDialog(parent, Qt::Tool | Qt::WindowStaysOnTopHint)
{
    setWindowTitle(QStringLiteral("🌐 翻译"));
    setFixedSize(500, 450);
    setStyleSheet(QStringLiteral("background: %1;").arg(DesignTokens::Dark::Background));

    auto *layout = new QVBoxLayout(this);
    layout->setContentsMargins(16, 16, 16, 16);
    layout->setSpacing(8);

    // Input
    m_input = new QTextEdit(this);
    m_input->setPlaceholderText(QStringLiteral("输入要翻译的文本..."));
    m_input->setMaximumHeight(140);
    m_input->setStyleSheet(QStringLiteral(
        "QTextEdit { background: %1; color: %2; border: 1px solid %3; border-radius: 8px;"
        "           padding: 10px; font-size: 14px; }"
        "QTextEdit:focus { border-color: %4; }"
    ).arg(DesignTokens::Dark::Surface, DesignTokens::Dark::TextPrimary,
          DesignTokens::Dark::Separator, DesignTokens::Dark::Accent));

    // Output
    m_output = new QTextEdit(this);
    m_output->setReadOnly(true);
    m_output->setPlaceholderText(QStringLiteral("翻译结果..."));
    m_output->setStyleSheet(QStringLiteral(
        "QTextEdit { background: %1; color: %2; border: 1px solid %3; border-radius: 8px;"
        "           padding: 10px; font-size: 14px; }"
    ).arg(DesignTokens::Dark::SurfaceSecondary, DesignTokens::Dark::TextPrimary,
          DesignTokens::Dark::Separator));

    m_status = new QLabel(this);
    m_status->setStyleSheet(QStringLiteral("color: %1; font-size: 12px; background: transparent;").arg(DesignTokens::Dark::TextTertiary));

    auto *btnLayout = new QHBoxLayout();
    auto *translateBtn = new QPushButton(QStringLiteral("翻译"), this);
    auto *copyBtn = new QPushButton(QStringLiteral("复制结果"), this);
    auto *swapBtn = new QPushButton(QStringLiteral("⇄"), this);

    QString btnStyle = QStringLiteral(
        "QPushButton { background: %1; color: %2; border: none; border-radius: 6px;"
        " padding: 8px 16px; font-size: 13px; }"
        "QPushButton:hover { background: %3; }"
    );
    translateBtn->setStyleSheet(btnStyle.arg(DesignTokens::Dark::Accent, DesignTokens::Dark::TextPrimary, DesignTokens::Dark::AccentHover));
    copyBtn->setStyleSheet(btnStyle.arg(DesignTokens::Dark::SurfaceSecondary, DesignTokens::Dark::TextPrimary, DesignTokens::Dark::Surface));
    swapBtn->setStyleSheet(btnStyle.arg(DesignTokens::Dark::SurfaceSecondary, DesignTokens::Dark::TextPrimary, DesignTokens::Dark::Surface));
    swapBtn->setToolTip(QStringLiteral("交换输入和输出"));

    btnLayout->addWidget(translateBtn);
    btnLayout->addWidget(copyBtn);
    btnLayout->addWidget(swapBtn);
    btnLayout->addStretch();

    layout->addWidget(m_input);
    layout->addWidget(m_output, 1);
    layout->addWidget(m_status);
    layout->addLayout(btnLayout);

    connect(translateBtn, &QPushButton::clicked, this, &TranslatorTool::translate);
    connect(copyBtn, &QPushButton::clicked, this, [this]() {
        QApplication::clipboard()->setText(m_output->toPlainText());
        m_status->setText(QStringLiteral("已复制翻译结果"));
    });
    connect(swapBtn, &QPushButton::clicked, this, [this]() {
        QString input = m_input->toPlainText();
        QString output = m_output->toPlainText();
        m_input->setPlainText(output);
        m_output->setPlainText(input);
    });
}

void TranslatorTool::translate()
{
    QString text = m_input->toPlainText().trimmed();
    if (text.isEmpty()) {
        m_status->setText(QStringLiteral("请输入文本"));
        return;
    }

    m_status->setText(QStringLiteral("翻译中..."));
    m_output->clear();

    // Detect language and translate (simple heuristic: if contains Chinese, translate to English, else to Chinese)
    bool hasChinese = text.contains(QRegularExpression("[\\x{4e00}-\\x{9fff}]"));
    QString sourceLang = hasChinese ? "zh" : "en";
    QString targetLang = hasChinese ? "en" : "zh";

    // Use Google Translate (free API endpoint)
    QUrl url("https://translate.googleapis.com/translate_a/single");
    QUrlQuery query;
    query.addQueryItem("client", "gtx");
    query.addQueryItem("sl", sourceLang);
    query.addQueryItem("tl", targetLang);
    query.addQueryItem("dt", "t");
    query.addQueryItem("q", text);
    url.setQuery(query);

    auto *mgr = new QNetworkAccessManager(this);
    QNetworkRequest request(url);
    request.setHeader(QNetworkRequest::UserAgentHeader,
                      "Mozilla/5.0 (compatible; MiaoTie/1.0)");

    auto *reply = mgr->get(request);
    connect(reply, &QNetworkReply::finished, this, [this, reply, mgr]() {
        reply->deleteLater();
        mgr->deleteLater();

        if (reply->error() == QNetworkReply::NoError) {
            QString response = QString::fromUtf8(reply->readAll());
            // Parse the response format: [[["translated text","source",...]],...]
            QRegularExpression re(R"regex(\["([^"]+)",")regex");
            auto match = re.match(response);
            if (match.hasMatch()) {
                m_output->setPlainText(match.captured(1));
                m_status->setText(QStringLiteral("翻译完成"));
            } else {
                m_status->setText(QStringLiteral("解析翻译结果失败"));
            }
        } else {
            m_status->setText(QStringLiteral("网络错误: ") + reply->errorString());
        }
    });
}
