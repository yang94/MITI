#include "ClipboardManager.h"
#include "settings/SettingsManager.h"

#include <QApplication>
#include <QMimeData>
#include <QFileInfo>
#include <QImage>
#include <QBuffer>
#include <QJsonDocument>
#include <QJsonArray>
#include <QStandardPaths>
#include <QDir>
#include <QDebug>

#ifdef Q_OS_WIN
#include <Windows.h>
#include <Psapi.h>
#endif

ClipboardManager *ClipboardManager::s_instance = nullptr;

ClipboardManager *ClipboardManager::instance()
{
    if (!s_instance) {
        s_instance = new ClipboardManager();
    }
    return s_instance;
}

ClipboardManager::ClipboardManager(QObject *parent)
    : QObject(parent)
    , m_clipboard(QApplication::clipboard())
{
    loadFromDisk();
}

void ClipboardManager::startMonitoring()
{
    if (m_timer) return;

    m_timer = new QTimer(this);
    m_timer->setTimerType(Qt::VeryCoarseTimer);
    connect(m_timer, &QTimer::timeout, this, &ClipboardManager::checkClipboard);
    m_timer->start(500); // Poll every 500ms
}

void ClipboardManager::stopMonitoring()
{
    if (m_timer) {
        m_timer->stop();
        delete m_timer;
        m_timer = nullptr;
    }
}

void ClipboardManager::checkClipboard()
{
    const QMimeData *mimeData = m_clipboard->mimeData();
    if (!mimeData) return;

    // Quick hash to detect actual changes
    QVariant hash;
    if (mimeData->hasImage()) {
        QImage img = qvariant_cast<QImage>(mimeData->imageData());
        QByteArray data;
        QBuffer buffer(&data);
        buffer.open(QIODevice::WriteOnly);
        img.save(&buffer, "PNG");
        hash = QVariant(data.size()); // Simple size-based hash for images
    } else if (mimeData->hasText()) {
        hash = QVariant(mimeData->text());
    } else if (mimeData->hasUrls()) {
        hash = QVariant(mimeData->urls().first().toString());
    } else {
        return;
    }

    if (hash == m_lastClipboardHash) return;
    m_lastClipboardHash = hash;

    QString sourceApp = detectSourceApp();
    QList<ClipboardItem> newItems;

    // --- Check for files ---
    if (mimeData->hasUrls()) {
        QList<QUrl> urls = mimeData->urls();
        for (const QUrl &url : urls) {
            if (!url.isLocalFile()) continue;
            QString filePath = url.toLocalFile();
            QFileInfo fi(filePath);
            if (!fi.exists()) continue;

            QByteArray imgData;
            ContentCategory cat = fi.isDir() ? ContentCategory::Folder : ContentCategory::File;
            if (isImageExtension(fi.suffix())) {
                QImage img(filePath);
                if (!img.isNull()) {
                    imgData = pngFromImage(img);
                    cat = ContentCategory::Image;
                }
            }

            ClipboardItem item;
            item.id = QUuid::createUuid();
            item.content = filePath;
            item.timestamp = QDateTime::currentDateTime();
            item.type = cat;
            item.imageData = imgData;
            item.sourceAppBundleId = sourceApp;
            newItems.append(item);
        }
    }
    // --- Image from clipboard ---
    else if (mimeData->hasImage()) {
        QImage img = qvariant_cast<QImage>(mimeData->imageData());
        QByteArray imgData = pngFromImage(img);

        ClipboardItem item;
        item.id = QUuid::createUuid();
        item.content = QStringLiteral("[图片]");
        item.timestamp = QDateTime::currentDateTime();
        item.type = ContentCategory::Image;
        item.imageData = imgData;
        item.sourceAppBundleId = sourceApp;
        newItems.append(item);
    }
    // --- Text ---
    else if (mimeData->hasText()) {
        QString text = mimeData->text().trimmed();
        if (text.isEmpty()) return;

        ClipboardItem item;
        item.id = QUuid::createUuid();
        item.content = text;
        item.timestamp = QDateTime::currentDateTime();
        item.type = ClipboardContentType::detect(text);
        item.imageData.clear();
        item.sourceAppBundleId = sourceApp;

        // Refine code type
        if (item.type == ContentCategory::Code) {
            item.type = ClipboardContentType::refineCodeType(item.type, sourceApp, text);
        }

        newItems.append(item);
    }

    if (newItems.isEmpty()) return;

    // Insert items
    for (const auto &newItem : newItems) {
        upsertItem(newItem);
    }

    // Trim
    int max = SettingsManager::instance().maxHistoryCount();
    while (m_items.size() > max) {
        m_items.removeLast();
    }

    saveToDisk();
    emit itemsChanged();

    // Notify copy pill
    if (!m_items.isEmpty()) {
        QVariantMap map;
        map["id"] = m_items.first().id.toString(QUuid::WithoutBraces);
        map["content"] = m_items.first().previewLine();
        map["type"] = static_cast<int>(m_items.first().type);
        map["sourceApp"] = m_items.first().sourceAppBundleId;
        emit newItemDetected(map);
    }
}

void ClipboardManager::upsertItem(const ClipboardItem &item)
{
    for (int i = 0; i < m_items.size(); ++i) {
        if (m_items[i].content == item.content) {
            // Move to top, update timestamp
            ClipboardItem moved = m_items.takeAt(i);
            moved.timestamp = QDateTime::currentDateTime();
            m_items.prepend(moved);
            return;
        }
    }
    m_items.prepend(item);
}

void ClipboardManager::copyToClipboard(const QVariantMap &item)
{
    QUuid id = QUuid::fromString(item["id"].toString());
    ClipboardItem found;
    bool ok = false;
    for (const auto &it : m_items) {
        if (it.id == id) { found = it; ok = true; break; }
    }
    if (!ok) return;

    // Temporarily stop monitoring to avoid self-trigger
    bool wasMonitoring = m_timer && m_timer->isActive();
    if (wasMonitoring) m_timer->stop();

    m_clipboard->clear();

    QMimeData *mime = new QMimeData();
    bool isFile = false;
    QFileInfo fi(found.content);
    if (fi.exists()) {
        mime->setUrls({QUrl::fromLocalFile(found.content)});
        isFile = true;
    }
    if (!found.imageData.isEmpty()) {
        QImage img;
        img.loadFromData(found.imageData, "PNG");
        mime->setImageData(img);
    }
    mime->setText(found.content);

    // Avoid self-reaction by resetting hash
    m_lastClipboardHash = QVariant(found.content);
    m_clipboard->setMimeData(mime);

    if (wasMonitoring) m_timer->start();
}

void ClipboardManager::deleteItem(const QUuid &id)
{
    m_items.erase(std::remove_if(m_items.begin(), m_items.end(),
        [&](const ClipboardItem &it) { return it.id == id; }),
        m_items.end());
    saveToDisk();
    emit itemsChanged();
}

void ClipboardManager::clearAll()
{
    m_items.clear();
    saveToDisk();
    emit itemsChanged();
}

void ClipboardManager::saveToDisk()
{
    QJsonArray arr;
    for (const auto &it : m_items) {
        arr.append(it.toJson());
    }
    QJsonDocument doc(arr);
    QDir dir(QStandardPaths::writableLocation(QStandardPaths::AppDataLocation));
    if (!dir.exists()) dir.mkpath(".");
    QFile file(dir.filePath("history.json"));
    if (file.open(QIODevice::WriteOnly)) {
        file.write(doc.toJson());
        file.close();
    }
}

void ClipboardManager::loadFromDisk()
{
    QDir dir(QStandardPaths::writableLocation(QStandardPaths::AppDataLocation));
    QFile file(dir.filePath("history.json"));
    if (!file.open(QIODevice::ReadOnly)) return;

    QByteArray data = file.readAll();
    file.close();

    QJsonDocument doc = QJsonDocument::fromJson(data);
    if (!doc.isArray()) return;

    QJsonArray arr = doc.array();
    for (const auto &val : arr) {
        if (val.isObject()) {
            m_items.append(ClipboardItem::fromJson(val.toObject()));
        }
    }
}

QString ClipboardManager::detectSourceApp() const
{
#ifdef Q_OS_WIN
    HWND hwnd = GetForegroundWindow();
    if (!hwnd) return {};

    DWORD pid;
    GetWindowThreadProcessId(hwnd, &pid);

    HANDLE hProcess = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, pid);
    if (!hProcess) return {};

    WCHAR path[MAX_PATH];
    DWORD size = MAX_PATH;
    if (QueryFullProcessImageNameW(hProcess, 0, path, &size)) {
        CloseHandle(hProcess);
        QString exePath = QString::fromWCharArray(path);
        QFileInfo fi(exePath);
        return fi.fileName(); // e.g., "notepad.exe"
    }
    CloseHandle(hProcess);
#endif
    return {};
}

QByteArray ClipboardManager::pngFromImage(const QImage &image) const
{
    QByteArray data;
    QBuffer buffer(&data);
    buffer.open(QIODevice::WriteOnly);
    image.save(&buffer, "PNG");
    return data;
}

bool ClipboardManager::isImageExtension(const QString &ext)
{
    static const QSet<QString> imageExts = {
        "png", "jpg", "jpeg", "gif", "bmp", "webp", "tiff",
        "tif", "heic", "heif", "svg", "ico", "raw", "psd"
    };
    return imageExts.contains(ext.toLower());
}
