#include "NotesTool.h"
#include "design/DesignTokens.h"

#include <QVBoxLayout>
#include <QHBoxLayout>
#include <QPushButton>
#include <QClipboard>
#include <QApplication>
#include <QDir>
#include <QStandardPaths>
#include <QFile>
#include <QTimer>

NotesTool::NotesTool(QWidget *parent)
    : QDialog(parent, Qt::Tool | Qt::WindowStaysOnTopHint)
{
    setWindowTitle(QStringLiteral("📝 便签"));
    setFixedSize(400, 350);
    setStyleSheet(QStringLiteral("background: %1;").arg(DesignTokens::Dark::Background));

    auto *layout = new QVBoxLayout(this);
    layout->setContentsMargins(16, 16, 16, 16);
    layout->setSpacing(8);

    m_editor = new QTextEdit(this);
    m_editor->setPlaceholderText(QStringLiteral("在这里记录临时笔记..."));
    m_editor->setStyleSheet(QStringLiteral(
        "QTextEdit {"
        "  background: %1;"
        "  color: %2;"
        "  border: 1px solid %3;"
        "  border-radius: 8px;"
        "  padding: 12px;"
        "  font-size: 14px;"
        "  selection-background-color: %4;"
        "}"
        "QTextEdit:focus { border-color: %4; }"
    ).arg(DesignTokens::Dark::Surface, DesignTokens::Dark::TextPrimary,
          DesignTokens::Dark::Separator, DesignTokens::Dark::Accent));

    m_status = new QLabel(this);
    m_status->setStyleSheet(QStringLiteral(
        "color: %1; font-size: 12px; background: transparent;"
    ).arg(DesignTokens::Dark::TextTertiary));

    auto *btnLayout = new QHBoxLayout();
    auto *saveBtn = new QPushButton(QStringLiteral("保存"), this);
    auto *copyBtn = new QPushButton(QStringLiteral("复制全部"), this);
    auto *clearBtn = new QPushButton(QStringLiteral("清空"), this);

    QString btnStyle = QStringLiteral(
        "QPushButton { background: %1; color: %2; border: none; border-radius: 6px;"
        " padding: 8px 14px; font-size: 13px; }"
        "QPushButton:hover { background: %3; }"
    );
    saveBtn->setStyleSheet(btnStyle.arg(DesignTokens::Dark::Accent, DesignTokens::Dark::TextPrimary, DesignTokens::Dark::AccentHover));
    copyBtn->setStyleSheet(btnStyle.arg(DesignTokens::Dark::SurfaceSecondary, DesignTokens::Dark::TextPrimary, DesignTokens::Dark::Surface));
    clearBtn->setStyleSheet(btnStyle.arg(DesignTokens::Dark::SurfaceSecondary, DesignTokens::Dark::TextPrimary, DesignTokens::Dark::Surface));

    btnLayout->addWidget(saveBtn);
    btnLayout->addWidget(copyBtn);
    btnLayout->addWidget(clearBtn);
    btnLayout->addStretch();

    layout->addWidget(m_editor, 1);
    layout->addWidget(m_status);
    layout->addLayout(btnLayout);

    connect(saveBtn, &QPushButton::clicked, this, &NotesTool::saveNote);
    connect(copyBtn, &QPushButton::clicked, this, [this]() {
        QApplication::clipboard()->setText(m_editor->toPlainText());
        m_status->setText(QStringLiteral("已复制到剪贴板"));
        QTimer::singleShot(2000, this, [this]() { m_status->clear(); });
    });
    connect(clearBtn, &QPushButton::clicked, this, [this]() { m_editor->clear(); });

    // Auto-save every 10 seconds
    auto *saveTimer = new QTimer(this);
    saveTimer->setInterval(10000);
    connect(saveTimer, &QTimer::timeout, this, &NotesTool::saveNote);
    saveTimer->start();

    loadNote();
}

void NotesTool::saveNote()
{
    QDir dir(QStandardPaths::writableLocation(QStandardPaths::AppDataLocation));
    if (!dir.exists()) dir.mkpath(".");
    QFile file(dir.filePath("notes.txt"));
    if (file.open(QIODevice::WriteOnly)) {
        file.write(m_editor->toPlainText().toUtf8());
        file.close();
        m_status->setText(QStringLiteral("已保存 ") + QTime::currentTime().toString("HH:mm:ss"));
        QTimer::singleShot(2000, this, [this]() { m_status->clear(); });
    }
}

void NotesTool::loadNote()
{
    QDir dir(QStandardPaths::writableLocation(QStandardPaths::AppDataLocation));
    QFile file(dir.filePath("notes.txt"));
    if (file.open(QIODevice::ReadOnly)) {
        m_editor->setPlainText(QString::fromUtf8(file.readAll()));
        file.close();
    }
}
