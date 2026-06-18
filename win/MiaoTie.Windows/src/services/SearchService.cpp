#include "SearchService.h"

SearchService::SearchService(QObject *parent)
    : QObject(parent)
{
}

QList<ClipboardItem> SearchService::filter(const QList<ClipboardItem> &items,
                                            const SearchFilter &filter) const
{
    QList<ClipboardItem> result;
    for (const auto &item : items) {
        // Category filter
        if (filter.categoryFilter != ContentCategory::Unknown) {
            if (item.type != filter.categoryFilter) continue;
        }

        // Text search
        if (!filter.searchText.isEmpty()) {
            if (!matchesSearch(item, filter.searchText)) continue;
        }

        result.append(item);
    }
    return result;
}

bool SearchService::matchesSearch(const ClipboardItem &item, const QString &query) const
{
    if (query.isEmpty()) return true;

    QString lowerContent = item.content.toLower();
    QString lowerQuery = query.toLower();

    // Direct content match
    if (lowerContent.contains(lowerQuery)) return true;

    // Type label match
    if (ClipboardContentType::label(item.type).toLower().contains(lowerQuery)) return true;

    // Source app match
    if (item.sourceAppBundleId.toLower().contains(lowerQuery)) return true;

    return false;
}

QString SearchService::highlightMatches(const QString &text, const QString &query,
                                         const QString &highlightStart,
                                         const QString &highlightEnd)
{
    if (query.isEmpty()) return text.toHtmlEscaped();

    QString result;
    int pos = 0;
    QString lower = text.toLower();
    QString lowerQuery = query.toLower();

    while (pos < text.length()) {
        int idx = lower.indexOf(lowerQuery, pos);
        if (idx < 0) {
            result += QString(text).mid(pos).toHtmlEscaped();
            break;
        }

        result += QString(text).mid(pos, idx - pos).toHtmlEscaped();
        result += highlightStart;
        result += QString(text).mid(idx, query.length()).toHtmlEscaped();
        result += highlightEnd;
        pos = idx + query.length();
    }

    return result;
}
