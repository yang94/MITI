#pragma once

#include <QDialog>
#include <QLineEdit>
#include <QLabel>

class QRTool : public QDialog
{
    Q_OBJECT

public:
    explicit QRTool(QWidget *parent = nullptr);

private:
    void generateQR();

    QLineEdit *m_input = nullptr;
    QLabel *m_qrPreview = nullptr;
    QLabel *m_status = nullptr;
    QPixmap m_qrPixmap;
};
