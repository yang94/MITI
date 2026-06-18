#pragma once

#include <QDialog>
#include <QLabel>

class ColorPickerTool : public QDialog
{
    Q_OBJECT

public:
    explicit ColorPickerTool(QWidget *parent = nullptr);

protected:
    void mousePressEvent(QMouseEvent *event) override;
    void mouseMoveEvent(QMouseEvent *event) override;
    void mouseReleaseEvent(QMouseEvent *event) override;

private:
    void pickColor();
    void displayColor(const QColor &color);

    QLabel *m_colorPreview = nullptr;
    QLabel *m_hexLabel = nullptr;
    QLabel *m_rgbLabel = nullptr;
    QLabel *m_instruction = nullptr;
    bool m_picking = false;
    QColor m_currentColor;
};
