#pragma once

#include "ClipboardContentType.h"
#include <QString>
#include <QUuid>
#include <QDateTime>
#include <QByteArray>
#include <QJsonObject>

/// Represents a single clipboard history item
struct ClipboardItem
{
    QUuid id;
    QString content;
    QDateTime timestamp;
    ContentCategory type = ContentCategory::Text;
    QByteArray imageData;
    QString sourceAppBundleId;

    // Convenience
    QString displayLabel() const;
    QString displayContent() const;
    QString previewLine() const;

    // Serialization
    QJsonObject toJson() const;
    static ClipboardItem fromJson(const QJsonObject &obj);

    bool operator==(const ClipboardItem &other) const { return id == other.id; }
};
