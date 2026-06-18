#include "ClipboardContentType.h"

#include <QFileInfo>
#include <QUrl>

const QRegularExpression ClipboardContentType::s_urlRegex(
    R"(^(https?://|www\.|ftp://)[^\s]+$)",
    QRegularExpression::CaseInsensitiveOption
);
const QRegularExpression ClipboardContentType::s_hexColorRegex(
    R"(^#([0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$)"
);
const QRegularExpression ClipboardContentType::s_rgbColorRegex(
    R"(^rgb\s*\(\s*\d{1,3}\s*,\s*\d{1,3}\s*,\s*\d{1,3}\s*\)$)"
);

ContentCategory ClipboardContentType::detect(const QString &content, bool isImage, bool isFile)
{
    if (isImage) return ContentCategory::Image;
    if (isFile) return ContentCategory::File;

    QString trimmed = content.trimmed();
    if (trimmed.isEmpty()) return ContentCategory::Text;

    // URL check
    if (isURL(trimmed)) return ContentCategory::URL;

    // Color check
    if (isColor(trimmed)) return ContentCategory::Color;

    // Address check
    if (isAddress(trimmed)) return ContentCategory::Address;

    // Contact check
    if (isContact(trimmed)) return ContentCategory::Contact;

    // Code check
    if (isCode(trimmed)) return ContentCategory::Code;

    // Markdown check
    if (isMarkdown(trimmed)) return ContentCategory::Markdown;

    return ContentCategory::Text;
}

QString ClipboardContentType::label(ContentCategory type)
{
    switch (type) {
        case ContentCategory::Text:     return QStringLiteral("文本");
        case ContentCategory::Image:    return QStringLiteral("图片");
        case ContentCategory::File:     return QStringLiteral("文件");
        case ContentCategory::Folder:   return QStringLiteral("文件夹");
        case ContentCategory::URL:      return QStringLiteral("链接");
        case ContentCategory::Code:     return QStringLiteral("代码");
        case ContentCategory::Swift:    return QStringLiteral("SWIFT");
        case ContentCategory::Ios:      return QStringLiteral("OBJ-C");
        case ContentCategory::Android:  return QStringLiteral("KT/JAVA");
        case ContentCategory::Markdown: return QStringLiteral("MD");
        case ContentCategory::Color:    return QStringLiteral("彩色");
        case ContentCategory::Address:  return QStringLiteral("地址");
        case ContentCategory::Contact:  return QStringLiteral("联系人");
        default:                        return QStringLiteral("其他");
    }
}

QString ClipboardContentType::iconText(ContentCategory type)
{
    switch (type) {
        case ContentCategory::Text:     return QStringLiteral("Aa");
        case ContentCategory::Image:    return QStringLiteral("🖼");
        case ContentCategory::File:     return QStringLiteral("📄");
        case ContentCategory::Folder:   return QStringLiteral("📁");
        case ContentCategory::URL:      return QStringLiteral("🔗");
        case ContentCategory::Code:     return QStringLiteral("</>");
        case ContentCategory::Markdown: return QStringLiteral("MD");
        case ContentCategory::Color:    return QStringLiteral("🎨");
        case ContentCategory::Address:  return QStringLiteral("📍");
        case ContentCategory::Contact:  return QStringLiteral("👤");
        default:                        return QStringLiteral("?");
    }
}

ContentCategory ClipboardContentType::refineCodeType(ContentCategory base, const QString &sourceApp, const QString &content)
{
    if (base != ContentCategory::Code) return base;

    QString lower = content.toLower();

    if (sourceApp.contains("Xcode", Qt::CaseInsensitive) ||
        sourceApp.contains("com.apple.dt.Xcode")) {
        if (lower.contains("@interface") || lower.contains("@implementation") ||
            lower.contains("#import <")) {
            return ContentCategory::Ios;
        }
        return ContentCategory::Swift;
    }

    if (sourceApp.contains("Android Studio", Qt::CaseInsensitive) ||
        sourceApp.contains("IntelliJ", Qt::CaseInsensitive)) {
        return ContentCategory::Android;
    }

    if (lower.contains(".swift") || lower.startsWith("import swift") ||
        lower.contains("let ") || lower.contains("var ")) {
        return ContentCategory::Swift;
    }
    if (lower.contains(".kt") || lower.contains(".java") ||
        lower.contains("fun ") || lower.contains("class ")) {
        return ContentCategory::Android;
    }

    return base;
}

bool ClipboardContentType::isURL(const QString &text)
{
    QString t = text.trimmed();
    if (s_urlRegex.match(t).hasMatch()) return true;

    QUrl url(t);
    return url.isValid() && url.scheme().length() > 0;
}

bool ClipboardContentType::isCode(const QString &text)
{
    QString t = text.trimmed();
    // Heuristic: contains programming keywords / syntax
    QStringList codePatterns = {
        "func ", "class ", "struct ", "enum ", "import ", "package ",
        "def ", "return ", "const ", "let ", "var ", "public ", "private ",
        "void ", "{", "}", "public class", "static void",
        "fn ", "impl ", "use ", "mod ",
        "function ", "=>", "export ", "require(",
        "#include", "#define", "#ifdef", "#pragma",
        "SELECT ", "INSERT ", "UPDATE ",
    };
    int score = 0;
    for (const auto &p : codePatterns) {
        if (t.contains(p, Qt::CaseInsensitive)) score++;
    }
    // Also check for braces-heavy content
    if (t.contains('{') && t.contains('}') && t.contains(';')) score++;
    return score >= 2;
}

bool ClipboardContentType::isMarkdown(const QString &text)
{
    QString t = text.trimmed();
    QStringList mdPatterns = {
        "## ", "### ", "```", "**", "__", "[", "](",
        "- ", "* ", "1. ", "> ", "---", "==="
    };
    int score = 0;
    for (const auto &p : mdPatterns) {
        if (t.contains(p)) score++;
    }
    return score >= 2 || (t.startsWith('#') && t.length() > 2);
}

bool ClipboardContentType::isColor(const QString &text)
{
    QString t = text.trimmed();
    if (s_hexColorRegex.match(t).hasMatch()) return true;
    if (s_rgbColorRegex.match(t).hasMatch()) return true;
    // HSL
    QRegularExpression hsl(R"(^hsl\s*\(\s*\d{1,3}\s*,\s*\d{1,3}%\s*,\s*\d{1,3}%\s*\)$)");
    if (hsl.match(t).hasMatch()) return true;
    return false;
}

bool ClipboardContentType::isAddress(const QString &text)
{
    QStringList addrKeywords = {
        "路", "街", "巷", "号", "省", "市", "区", "县",
        "Road", "Street", "Avenue", "Lane", "Building",
        "Apt", "Suite", "Floor",
    };
    int score = 0;
    for (const auto &k : addrKeywords) {
        if (text.contains(k, Qt::CaseInsensitive)) score++;
    }
    return score >= 2;
}

bool ClipboardContentType::isContact(const QString &text)
{
    // Phone number pattern
    QRegularExpression phone(R"((\+?\d{1,3}[-.\s]?)?\(?\d{2,4}\)?[-.\s]?\d{3,4}[-.\s]?\d{3,6})");
    QRegularExpression email(R"([a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,})");

    bool hasPhone = phone.match(text).hasMatch();
    bool hasEmail = email.match(text).hasMatch();
    bool hasName = text.contains(QRegularExpression(R"([姓名][:：])"));

    return (hasPhone && hasEmail) || (hasPhone && hasName) || (hasEmail && hasName);
}
