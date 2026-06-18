#pragma once

#include "models/ClipboardItem.h"
#include "models/FilterGroup.h"
#include <QObject>
#include <QList>

/// Search and filter service for clipboard items
class SearchService : public QObject
{
    Q_OBJECT

public:
    explicit SearchService(QObject *parent = nullptr);

    /// Filter items by search text and category
    QList<ClipboardItem> filter(const QList<ClipboardItem> &items,
                                const SearchFilter &filter) const;

    /// Highlight matching parts in text
    static QString highlightMatches(const QString &text, const QString &query,
                                    const QString &highlightStart = QStringLiteral("<b style='color:#FFD60A'>"),
                                    const QString &highlightEnd = QStringLiteral("</b>"));

signals:
    void filterChanged();

private:
    bool matchesSearch(const ClipboardItem &item, const QString &query) const;
};
