#include "MarkdownPreview.h"
#include "design/DesignTokens.h"

#include <QVBoxLayout>
#include <QRegularExpression>

MarkdownPreview::MarkdownPreview(QWidget *parent)
    : QWidget(parent)
{
    setupUi();
}

void MarkdownPreview::setupUi()
{
    auto *layout = new QVBoxLayout(this);
    layout->setContentsMargins(0, 0, 0, 0);
    layout->setSpacing(0);

    m_viewer = new QTextEdit(this);
    m_viewer->setReadOnly(true);
    m_viewer->setFrameShape(QFrame::NoFrame);
    m_viewer->setVerticalScrollBarPolicy(Qt::ScrollBarAsNeeded);
    m_viewer->setStyleSheet(QStringLiteral(
        "QTextEdit {"
        "  background: %1;"
        "  color: %2;"
        "  border: none;"
        "  padding: 16px;"
        "  border-radius: %3px;"
        "  font-size: 13px;"
        "  line-height: 1.6;"
        "}"
    ).arg(DesignTokens::Dark::Surface,
          DesignTokens::Dark::TextPrimary,
          QString::number(DesignTokens::RadiusMedium)));

    layout->addWidget(m_viewer);
}

void MarkdownPreview::setMarkdown(const QString &markdown)
{
    m_viewer->setHtml(markdownToHtml(markdown));
}

void MarkdownPreview::clear()
{
    m_viewer->clear();
}

QString MarkdownPreview::markdownToHtml(const QString &md) const
{
    QString html = md.toHtmlEscaped();
    QStringList lines = html.split('\n');

    QString bg = DesignTokens::Dark::SurfaceSecondary;
    QString accent = DesignTokens::Dark::Accent;
    QString text1 = DesignTokens::Dark::TextPrimary;
    QString text2 = DesignTokens::Dark::TextSecondary;
    QString warning = DesignTokens::Dark::Warning;

    QString result;
    result += QStringLiteral(
        "<html><head><style>"
        "body { font-family: 'Segoe UI', sans-serif; font-size: 13px; line-height: 1.6; color: %1; margin: 0; }"
        "h1 { font-size: 22px; font-weight: 700; margin: 16px 0 8px; color: %1; border-bottom: 1px solid %2; padding-bottom: 4px; }"
        "h2 { font-size: 18px; font-weight: 600; margin: 14px 0 6px; color: %1; }"
        "h3 { font-size: 15px; font-weight: 600; margin: 12px 0 4px; color: %1; }"
        "h4 { font-size: 14px; font-weight: 600; margin: 10px 0 4px; color: %1; }"
        "code { background: %3; padding: 1px 5px; border-radius: 3px; font-family: 'Cascadia Code', monospace; font-size: 12px; color: %5; }"
        "pre { background: %3; padding: 12px 16px; border-radius: 8px; overflow-x: auto; }"
        "pre code { background: transparent; padding: 0; color: %1; }"
        "blockquote { border-left: 3px solid %4; padding: 4px 12px; margin: 8px 0; color: %2; background: %3; border-radius: 0 6px 6px 0; }"
        "ul, ol { padding-left: 24px; margin: 4px 0; }"
        "li { margin: 2px 0; }"
        "a { color: %4; text-decoration: none; }"
        "a:hover { text-decoration: underline; }"
        "hr { border: none; border-top: 1px solid %2; margin: 12px 0; }"
        "strong { font-weight: 600; color: %1; }"
        "table { border-collapse: collapse; width: 100%%; margin: 8px 0; }"
        "th, td { border: 1px solid %2; padding: 6px 10px; text-align: left; }"
        "th { background: %3; font-weight: 600; }"
        "</style></head><body>"
    ).arg(text1, DesignTokens::Dark::Separator, bg, accent, warning);

    bool inCode = false;
    bool inList = false;
    QString codeBlock;
    QString codeLang;

    for (int i = 0; i < lines.size(); ++i) {
        const QString &line = lines[i];

        // Code block
        if (line.startsWith("```")) {
            if (inCode) {
                result += QStringLiteral("<pre><code>") + codeBlock + QStringLiteral("</code></pre>");
                codeBlock.clear();
                inCode = false;
            } else {
                inCode = true;
                codeLang = line.mid(3).trimmed();
                if (inList) { result += QStringLiteral("</ul>"); inList = false; }
            }
            continue;
        }

        if (inCode) {
            if (!codeBlock.isEmpty()) codeBlock += '\n';
            codeBlock += line;
            continue;
        }

        // Headers
        QRegularExpression hRe(R"(^(#{1,6})\s+(.+)$)");
        auto hMatch = hRe.match(line);
        if (hMatch.hasMatch()) {
            if (inList) { result += QStringLiteral("</ul>"); inList = false; }
            int level = hMatch.captured(1).length();
            result += QStringLiteral("<h%1>%2</h%1>").arg(level).arg(hMatch.captured(2));
            continue;
        }

        // Blockquote
        if (line.startsWith("&gt; ")) {
            if (inList) { result += QStringLiteral("</ul>"); inList = false; }
            result += QStringLiteral("<blockquote>%1</blockquote>").arg(line.mid(5));
            continue;
        }

        // Unordered list
        QRegularExpression ulRe(R"(^[\-\*]\s+(.+)$)");
        auto ulMatch = ulRe.match(line);
        if (ulMatch.hasMatch()) {
            if (!inList) { result += QStringLiteral("<ul>"); inList = true; }
            result += QStringLiteral("<li>%1</li>").arg(ulMatch.captured(1));
            continue;
        }

        // Ordered list
        QRegularExpression olRe(R"(^\d+\.\s+(.+)$)");
        auto olMatch = olRe.match(line);
        if (olMatch.hasMatch()) {
            if (!inList) { result += QStringLiteral("<ol>"); inList = true; }
            result += QStringLiteral("<li>%1</li>").arg(olMatch.captured(1));
            continue;
        }

        if (inList && !line.trimmed().isEmpty()) {
            result += QStringLiteral("</ul>");
            inList = false;
        }

        // Horizontal rule
        if (line.trimmed() == "---" || line.trimmed() == "***") {
            result += QStringLiteral("<hr>");
            continue;
        }

        // Bold
        QString processed = line;
        processed.replace(QRegularExpression(R"(\*\*(.+?)\*\*)"), QStringLiteral("<strong>\\1</strong>"));
        processed.replace(QRegularExpression(R"(__([^_]+)__)"), QStringLiteral("<strong>\\1</strong>"));

        // Italic
        processed.replace(QRegularExpression(R"(\*(.+?)\*)"), QStringLiteral("<em>\\1</em>"));

        // Inline code (within a line that's not a code block)
        processed.replace(QRegularExpression(R"(`([^`]+)`)"), QStringLiteral("<code>\\1</code>"));

        // Links [text](url)
        processed.replace(QRegularExpression(R"(\[([^\]]+)\]\(([^)]+)\))"),
                          QStringLiteral("<a href='\\2'>\\1</a>"));

        if (processed.trimmed().isEmpty()) {
            result += QStringLiteral("<br>");
        } else {
            result += QStringLiteral("<p>%1</p>").arg(processed);
        }
    }

    if (inCode) {
        result += QStringLiteral("<pre><code>") + codeBlock + QStringLiteral("</code></pre>");
    }
    if (inList) {
        result += QStringLiteral("</ul>");
    }

    result += QStringLiteral("</body></html>");
    return result;
}
