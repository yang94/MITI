#pragma once

#include "models/ClipboardItem.h"
#include <QObject>
#include <QTimer>
#include <QClipboard>
#include <QList>
#include <QVariantMap>

/// Monitors Windows clipboard and maintains a history of items (singleton)
class ClipboardManager : public QObject
{
    Q_OBJECT

public:
    static ClipboardManager *instance();

    const QList<ClipboardItem> &items() const { return m_items; }
    int itemCount() const { return m_items.size(); }

    void startMonitoring();
    void stopMonitoring();

    /// Write item back to clipboard for pasting
    void copyToClipboard(const QVariantMap &item);

    /// Delete a single item
    void deleteItem(const QUuid &id);

    /// Clear entire history
    void clearAll();

signals:
    void newItemDetected(const QVariantMap &item);
    void itemsChanged();

private slots:
    void checkClipboard();

private:
    explicit ClipboardManager(QObject *parent = nullptr);

    void upsertItem(const ClipboardItem &item);
    void saveToDisk();
    void loadFromDisk();
    QString detectSourceApp() const;
    QByteArray pngFromImage(const QImage &image) const;
    static bool isImageExtension(const QString &ext);

    static ClipboardManager *s_instance;
    QClipboard *m_clipboard = nullptr;
    QTimer *m_timer = nullptr;
    QList<ClipboardItem> m_items;
    QString m_storageKey = QStringLiteral("MiaoTie_ClipboardHistory");
    int m_maxItems = 500;
    QVariant m_lastClipboardHash; // For detecting changes
};
