#include "CodePreview.h"
#include "design/DesignTokens.h"

#include <QVBoxLayout>
#include <QHBoxLayout>
#include <QScrollBar>
#include <QRegularExpression>
#include <QFontDatabase>
#include <QTextBlock>

CodePreview::CodePreview(QWidget *parent)
    : QWidget(parent)
{
    setupUi();
}

void CodePreview::setupUi()
{
    auto *layout = new QVBoxLayout(this);
    layout->setContentsMargins(0, 0, 0, 0);
    layout->setSpacing(0);

    // Header
    m_header = new QWidget(this);
    m_header->setFixedHeight(36);
    m_header->setStyleSheet(QStringLiteral(
        "background: %1; border-radius: %2px;"
    ).arg(DesignTokens::Dark::SurfaceSecondary, QString::number(DesignTokens::RadiusMedium)));

    auto *headerLayout = new QHBoxLayout(m_header);
    headerLayout->setContentsMargins(16, 4, 16, 4);

    m_langLabel = new QLabel(m_header);
    m_langLabel->setStyleSheet(QStringLiteral(
        "color: %1; font-size: 11px; font-weight: 600; background: transparent;"
    ).arg(DesignTokens::Dark::Accent));

    headerLayout->addWidget(m_langLabel);
    headerLayout->addStretch();

    // Code editor
    m_editor = new QTextEdit(this);
    m_editor->setReadOnly(true);
    m_editor->setFrameShape(QFrame::NoFrame);
    m_editor->setVerticalScrollBarPolicy(Qt::ScrollBarAsNeeded);

    // Monospace font
    QFont monoFont(DesignTokens::FontFamilyMono, 12);
    m_editor->setFont(monoFont);

    m_editor->setStyleSheet(QStringLiteral(
        "QTextEdit {"
        "  background: %1;"
        "  color: %2;"
        "  border: none;"
        "  padding: 12px 16px;"
        "  selection-background-color: %3;"
        "  border-radius: 0 0 %4px %4px;"
        "}"
    ).arg(DesignTokens::Dark::Surface,
          DesignTokens::Dark::TextPrimary,
          DesignTokens::Dark::Accent,
          QString::number(DesignTokens::RadiusMedium)));

    layout->addWidget(m_header);
    layout->addWidget(m_editor, 1);
}

void CodePreview::setCode(const QString &code, const QString &language)
{
    QString lang = language.isEmpty() ? detectLanguage(code) : language;
    m_langLabel->setText(lang.toUpper());
    applyHighlighting(code, lang);
}

void CodePreview::clear()
{
    m_editor->clear();
    m_langLabel->clear();
}

QString CodePreview::detectLanguage(const QString &code) const
{
    QString lower = code.toLower();
    if (lower.contains("func ") || lower.contains("let ") || lower.contains("import swift"))
        return QStringLiteral("swift");
    if (lower.contains("@interface") || lower.contains("#import <"))
        return QStringLiteral("objc");
    if (lower.contains("class ") && lower.contains("void "))
        return QStringLiteral("java");
    if (lower.contains("fun ") || lower.contains("val "))
        return QStringLiteral("kotlin");
    if (lower.contains("def ") || lower.contains("import ") || lower.contains("print("))
        return QStringLiteral("python");
    if (lower.contains("function ") || lower.contains("const ") || lower.contains("=>"))
        return QStringLiteral("javascript");
    if (lower.contains("#include") || lower.contains("int main"))
        return QStringLiteral("cpp");
    if (lower.contains("struct ") || lower.contains("impl ") || lower.contains("fn "))
        return QStringLiteral("rust");
    if (lower.contains("package ") && lower.contains("import ("))
        return QStringLiteral("go");
    if (lower.contains("echo ") || lower.contains("#!/bin/"))
        return QStringLiteral("shell");
    if (lower.contains("<!doctype") || lower.contains("<div"))
        return QStringLiteral("html");
    return QStringLiteral("plain");
}

void CodePreview::applyHighlighting(const QString &code, const QString &language)
{
    m_editor->setPlainText(code);

    // Simple keyword-based syntax highlighting using rich text
    // For a production version, use KSyntaxHighlighting or similar
    QStringList keywords;
    if (language == "swift" || language == "swift") {
        keywords = {"func", "let", "var", "class", "struct", "enum", "import",
                     "return", "if", "else", "for", "while", "guard", "switch",
                     "case", "default", "break", "continue", "public", "private",
                     "internal", "static", "override", "mutating", "throws", "try",
                     "catch", "async", "await", "in", "where", "protocol", "extension"};
    } else if (language == "python" || language == "python") {
        keywords = {"def", "class", "import", "from", "return", "if", "elif",
                     "else", "for", "while", "break", "continue", "try", "except",
                     "finally", "with", "as", "lambda", "yield", "pass", "raise",
                     "in", "not", "and", "or", "True", "False", "None", "self"};
    } else {
        keywords = {"class", "public", "private", "static", "void", "int", "float",
                     "double", "bool", "char", "return", "if", "else", "for", "while",
                     "break", "continue", "switch", "case", "default", "new", "delete",
                     "try", "catch", "throw", "import", "package", "const", "let",
                     "var", "function", "async", "await", "export", "default"};
    }

    QStringList lines = code.split('\n');
    for (int i = 0; i < lines.size(); ++i) {
        for (const auto &kw : keywords) {
            // Simple word-boundary matching (for demo purposes)
            QRegularExpression re(QStringLiteral(R"(\b%1\b)").arg(kw));
            auto match = re.match(lines[i]);
            if (match.hasMatch()) {
                QTextCursor cursor(m_editor->document()->findBlockByLineNumber(i));
                QTextCharFormat fmt;
                fmt.setForeground(QColor(DesignTokens::Dark::Warning));
                // Highlight all occurrences in line
                auto it = re.globalMatch(lines[i]);
                while (it.hasNext()) {
                    auto m = it.next();
                    QTextCursor c = m_editor->textCursor();
                    c.setPosition(cursor.position() + m.capturedStart());
                    c.setPosition(cursor.position() + m.capturedEnd(), QTextCursor::KeepAnchor);
                    c.mergeCharFormat(fmt);
                }
            }
        }
    }
}
