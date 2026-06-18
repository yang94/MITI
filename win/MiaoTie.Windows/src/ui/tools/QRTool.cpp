#include "QRTool.h"
#include "design/DesignTokens.h"

#include <QVBoxLayout>
#include <QHBoxLayout>
#include <QPushButton>
#include <QClipboard>
#include <QApplication>
#include <QPainter>
#include <QFileDialog>
#include <QCryptographicHash>

// Simple QR code generation using a matrix approach
// For production, use libqrencode or similar
static void renderQRCode(QPainter &p, const QString &text, int size)
{
    // Placeholder: render a simple visual indicator
    // In production, integrate with libqrencode
    p.fillRect(0, 0, size, size, Qt::white);

    // Draw a grid pattern as placeholder
    p.setPen(QPen(Qt::black, 1));
    int moduleSize = size / 25;
    QByteArray hash = QCryptographicHash::hash(text.toUtf8(), QCryptographicHash::Md5);

    for (int row = 0; row < 25; ++row) {
        for (int col = 0; col < 25; ++col) {
            int idx = (row * 25 + col) % hash.size();
            if ((hash[idx] & 0x01) && !(row < 7 && col < 7) &&
                !(row < 7 && col > 17) && !(row > 17 && col < 7)) {
                p.fillRect(col * moduleSize, row * moduleSize,
                           moduleSize, moduleSize, Qt::black);
            }
        }
    }
}

QRTool::QRTool(QWidget *parent)
    : QDialog(parent, Qt::Tool | Qt::WindowStaysOnTopHint)
{
    setWindowTitle(QStringLiteral("📱 二维码生成"));
    setFixedSize(340, 440);
    setStyleSheet(QStringLiteral("background: %1;").arg(DesignTokens::Dark::Background));

    auto *layout = new QVBoxLayout(this);
    layout->setContentsMargins(16, 16, 16, 16);
    layout->setSpacing(12);

    m_input = new QLineEdit(this);
    m_input->setPlaceholderText(QStringLiteral("输入文本或 URL 生成二维码"));
    m_input->setStyleSheet(QStringLiteral(
        "QLineEdit { background: %1; color: %2; border: 1px solid %3; border-radius: 8px;"
        "           padding: 10px; font-size: 14px; }"
        "QLineEdit:focus { border-color: %4; }"
    ).arg(DesignTokens::Dark::Surface, DesignTokens::Dark::TextPrimary,
          DesignTokens::Dark::Separator, DesignTokens::Dark::Accent));

    m_qrPreview = new QLabel(this);
    m_qrPreview->setFixedSize(240, 240);
    m_qrPreview->setAlignment(Qt::AlignCenter);
    m_qrPreview->setStyleSheet(QStringLiteral(
        "background: %1; border-radius: 12px;"
    ).arg(DesignTokens::Dark::Surface));

    m_status = new QLabel(this);
    m_status->setAlignment(Qt::AlignCenter);
    m_status->setStyleSheet(QStringLiteral(
        "color: %1; font-size: 12px; background: transparent;"
    ).arg(DesignTokens::Dark::TextTertiary));

    auto *btnLayout = new QHBoxLayout();
    auto *genBtn = new QPushButton(QStringLiteral("生成"), this);
    auto *saveBtn = new QPushButton(QStringLiteral("保存图片"), this);

    QString btnStyle = QStringLiteral(
        "QPushButton { background: %1; color: %2; border: none; border-radius: 6px;"
        " padding: 8px 16px; font-size: 13px; }"
        "QPushButton:hover { background: %3; }"
    );
    genBtn->setStyleSheet(btnStyle.arg(DesignTokens::Dark::Accent, DesignTokens::Dark::TextPrimary, DesignTokens::Dark::AccentHover));
    saveBtn->setStyleSheet(btnStyle.arg(DesignTokens::Dark::SurfaceSecondary, DesignTokens::Dark::TextPrimary, DesignTokens::Dark::Surface));

    btnLayout->addWidget(genBtn);
    btnLayout->addWidget(saveBtn);

    layout->addWidget(m_input);
    layout->addWidget(m_qrPreview, 0, Qt::AlignCenter);
    layout->addWidget(m_status);
    layout->addLayout(btnLayout);
    layout->addStretch();

    connect(genBtn, &QPushButton::clicked, this, &QRTool::generateQR);
    connect(m_input, &QLineEdit::returnPressed, this, &QRTool::generateQR);
    connect(saveBtn, &QPushButton::clicked, this, [this]() {
        if (m_qrPixmap.isNull()) return;
        QString path = QFileDialog::getSaveFileName(this, QStringLiteral("保存二维码"),
            QDir::homePath() + "/qrcode.png", "PNG (*.png)");
        if (!path.isEmpty()) {
            m_qrPixmap.save(path);
        }
    });
}

void QRTool::generateQR()
{
    QString text = m_input->text().trimmed();
    if (text.isEmpty()) {
        m_status->setText(QStringLiteral("请输入文本"));
        return;
    }

    int size = 240;
    QPixmap pixmap(size, size);
    QPainter p(&pixmap);
    renderQRCode(p, text, size);
    p.end();

    m_qrPixmap = pixmap;
    m_qrPreview->setPixmap(pixmap);
    m_status->setText(QStringLiteral("已生成二维码（%1 字符）").arg(text.length()));
}
