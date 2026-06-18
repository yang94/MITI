#pragma once

#include <QString>
#include <QStringList>
#include <QRegularExpression>

enum class ContentCategory {
    Text,
    Image,
    File,
    Folder,
    URL,
    Code,
    Swift,
    Ios,
    Android,
    Markdown,
    Color,
    Address,
    Contact,
    Unknown
};

class ClipboardContentType
{
public:
    static ContentCategory detect(const QString &content, bool isImage = false, bool isFile = false);
    static QString label(ContentCategory type);
    static QString iconText(ContentCategory type);
    static ContentCategory refineCodeType(ContentCategory base, const QString &sourceApp, const QString &content);

private:
    static bool isURL(const QString &text);
    static bool isCode(const QString &text);
    static bool isMarkdown(const QString &text);
    static bool isColor(const QString &text);
    static bool isAddress(const QString &text);
    static bool isContact(const QString &text);

    static const QRegularExpression s_urlRegex;
    static const QRegularExpression s_hexColorRegex;
    static const QRegularExpression s_rgbColorRegex;
};
