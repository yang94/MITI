#include "CalculatorTool.h"
#include "design/DesignTokens.h"

#include <QVBoxLayout>
#include <QPushButton>
#include <QClipboard>
#include <QApplication>
#include <QJSEngine>
#include <QJSValue>

CalculatorTool::CalculatorTool(QWidget *parent)
    : QDialog(parent, Qt::Tool | Qt::WindowStaysOnTopHint)
{
    setWindowTitle(QStringLiteral("🔢 计算器"));
    setFixedSize(320, 380);
    setStyleSheet(QStringLiteral("background: %1;").arg(DesignTokens::Dark::Background));

    auto *layout = new QVBoxLayout(this);
    layout->setContentsMargins(16, 16, 16, 16);
    layout->setSpacing(8);

    m_input = new QLineEdit(this);
    m_input->setPlaceholderText(QStringLiteral("输入计算表达式，例如: 2 + 3 * 4"));
    m_input->setStyleSheet(QStringLiteral(
        "QLineEdit { background: %1; color: %2; border: 1px solid %3; border-radius: 8px;"
        "           padding: 10px; font-size: 16px; font-family: '%4'; }"
        "QLineEdit:focus { border-color: %5; }"
    ).arg(DesignTokens::Dark::Surface, DesignTokens::Dark::TextPrimary,
          DesignTokens::Dark::Separator, DesignTokens::FontFamilyMono,
          DesignTokens::Dark::Accent));

    m_result = new QLabel(this);
    m_result->setAlignment(Qt::AlignRight);
    m_result->setStyleSheet(QStringLiteral(
        "color: %1; font-size: 28px; font-weight: 700; padding: 8px;"
        "font-family: '%2'; background: %3; border-radius: 8px;"
    ).arg(DesignTokens::Dark::TextPrimary, DesignTokens::FontFamilyMono,
          DesignTokens::Dark::Surface));

    m_history = new QLabel(this);
    m_history->setWordWrap(true);
    m_history->setStyleSheet(QStringLiteral(
        "color: %1; font-size: 12px; padding: 4px; background: transparent;"
    ).arg(DesignTokens::Dark::TextTertiary));

    auto *btnLayout = new QHBoxLayout();
    auto *calcBtn = new QPushButton(QStringLiteral("计算"), this);
    auto *copyBtn = new QPushButton(QStringLiteral("复制结果"), this);

    QString btnStyle = QStringLiteral(
        "QPushButton { background: %1; color: %2; border: none; border-radius: 6px;"
        "             padding: 8px 16px; font-size: 13px; }"
        "QPushButton:hover { background: %3; }"
    );
    calcBtn->setStyleSheet(btnStyle.arg(DesignTokens::Dark::Accent, DesignTokens::Dark::TextPrimary, DesignTokens::Dark::AccentHover));
    copyBtn->setStyleSheet(btnStyle.arg(DesignTokens::Dark::SurfaceSecondary, DesignTokens::Dark::TextPrimary, DesignTokens::Dark::Surface));

    btnLayout->addWidget(calcBtn);
    btnLayout->addWidget(copyBtn);
    btnLayout->addStretch();

    layout->addWidget(m_input);
    layout->addWidget(m_result);
    layout->addWidget(m_history);
    layout->addLayout(btnLayout);
    layout->addStretch();

    connect(calcBtn, &QPushButton::clicked, this, &CalculatorTool::evaluate);
    connect(m_input, &QLineEdit::returnPressed, this, &CalculatorTool::evaluate);
    connect(copyBtn, &QPushButton::clicked, this, [this]() {
        QApplication::clipboard()->setText(m_result->text());
    });
}

void CalculatorTool::evaluate()
{
    QString expr = m_input->text().trimmed();
    if (expr.isEmpty()) return;

    // Simple expression evaluator using QScriptEngine (deprecated but functional)
    // For production, use a proper math parser
    QJSEngine engine;
    QJSValue result = engine.evaluate(expr);

    if (result.isError()) {
        m_result->setText(QStringLiteral("错误"));
        m_result->setStyleSheet(QStringLiteral(
            "color: %1; font-size: 28px; font-weight: 700; padding: 8px;"
            "font-family: '%2'; background: %3; border-radius: 8px;"
        ).arg(DesignTokens::Dark::Danger, DesignTokens::FontFamilyMono, DesignTokens::Dark::Surface));
    } else {
        double val = result.toNumber();
        QString resStr;
        if (val == static_cast<long long>(val)) {
            resStr = QString::number(static_cast<long long>(val));
        } else {
            resStr = QString::number(val, 'g', 12);
        }
        m_result->setText(resStr);
        m_result->setStyleSheet(QStringLiteral(
            "color: %1; font-size: 28px; font-weight: 700; padding: 8px;"
            "font-family: '%2'; background: %3; border-radius: 8px;"
        ).arg(DesignTokens::Dark::TextPrimary, DesignTokens::FontFamilyMono, DesignTokens::Dark::Surface));

        m_historyItems.prepend(expr + QStringLiteral(" = ") + resStr);
        if (m_historyItems.size() > 10) m_historyItems.removeLast();

        QString hist = QStringLiteral("历史:\n") + m_historyItems.join("\n");
        m_history->setText(hist);
    }
}
