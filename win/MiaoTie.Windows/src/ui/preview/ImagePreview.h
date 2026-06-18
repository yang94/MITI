#pragma once

#include <QWidget>
#include <QLabel>
#include <QImage>

/// Preview widget for image clipboard items with basic analysis info
class ImagePreview : public QWidget
{
    Q_OBJECT

public:
    explicit ImagePreview(QWidget *parent = nullptr);

    void setImage(const QByteArray &data);
    void setImage(const QImage &src);
    void setImagePath(const QString &path);
    void clear();

private:
    void setupUi();

    QLabel *m_imageLabel = nullptr;
    QLabel *m_infoLabel = nullptr;
    QLabel *m_sizeLabel = nullptr;
    QWidget *m_infoPanel = nullptr;
};
