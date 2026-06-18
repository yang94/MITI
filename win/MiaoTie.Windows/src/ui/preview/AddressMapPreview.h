#pragma once

#include <QWidget>
#include <QLabel>

/// Simple address/map preview placeholder
class AddressMapPreview : public QWidget
{
    Q_OBJECT

public:
    explicit AddressMapPreview(QWidget *parent = nullptr);

    void setAddress(const QString &address);
    void clear();

private:
    void setupUi();

    QLabel *m_addressLabel = nullptr;
    QLabel *m_mapPlaceholder = nullptr;
};
