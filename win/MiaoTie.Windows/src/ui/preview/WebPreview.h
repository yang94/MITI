#pragma once

#include <QWidget>
#include <QLabel>
#include <QVBoxLayout>

/// URL / web content preview with title/description extraction
class WebPreview : public QWidget
{
    Q_OBJECT

public:
    explicit WebPreview(QWidget *parent = nullptr);

    void setUrl(const QString &url);
    void clear();

private:
    void setupUi();
    void fetchMetadata(const QString &url);

    QLabel *m_titleLabel = nullptr;
    QLabel *m_urlLabel = nullptr;
    QLabel *m_descLabel = nullptr;
    QLabel *m_iconLabel = nullptr;
};
