#include "ClipboardItem.h"
#include <QJsonArray>
#include <QFileInfo>

QString ClipboardItem::displayLabel() const
{
    // File paths: show extension
    if (content.startsWith('/') || content.startsWith('\\') ||
        QRegularExpression(R"(^[A-Za-z]:\\)").match(content).hasMatch()) {
        QFileInfo fi(content);
        if (fi.isDir()) return QStringLiteral("文件夹");
        QString ext = fi.suffix().toUpper();
        if (!ext.isEmpty()) return ext;
    }
    return ClipboardContentType::label(type);
}

QString ClipboardItem::displayContent() const
{
    QString trimmed = content.trimmed();
    if (trimmed.startsWith('/') || trimmed.startsWith('\\') ||
        QRegularExpression(R"(^[A-Za-z]:\\)").match(trimmed).hasMatch()) {
        return QFileInfo(trimmed).fileName();
    }
    return trimmed;
}

QString ClipboardItem::previewLine() const
{
    QString c = displayContent();
    if (type == ContentCategory::Image) {
        return QStringLiteral("[图片] %1").arg(c);
    }
    if (c.length() > 120) {
        return c.left(120) + QStringLiteral("...");
    }
    return c;
}

QJsonObject ClipboardItem::toJson() const
{
    QJsonObject obj;
    obj["id"] = id.toString(QUuid::WithoutBraces);
    obj["content"] = content;
    obj["timestamp"] = timestamp.toMSecsSinceEpoch();
    obj["type"] = static_cast<int>(type);
    obj["sourceApp"] = sourceAppBundleId;
    if (!imageData.isEmpty()) {
        obj["imageData"] = QString::fromUtf8(imageData.toBase64());
    }
    return obj;
}

ClipboardItem ClipboardItem::fromJson(const QJsonObject &obj)
{
    ClipboardItem item;
    item.id = QUuid::fromString(obj["id"].toString());
    item.content = obj["content"].toString();
    item.timestamp = QDateTime::fromMSecsSinceEpoch(obj["timestamp"].toVariant().toLongLong());
    item.type = static_cast<ContentCategory>(obj["type"].toInt());
    item.sourceAppBundleId = obj["sourceApp"].toString();
    if (obj.contains("imageData")) {
        item.imageData = QByteArray::fromBase64(obj["imageData"].toString().toUtf8());
    }
    return item;
}
