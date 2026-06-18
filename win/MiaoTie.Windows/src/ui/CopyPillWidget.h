#pragma once

#include <QWidget>
#include <QLabel>
#include <QTimer>
#include <QVariantMap>
#include <QPropertyAnimation>

/// Dynamic-Island style floating pill that appears on copy
class CopyPillWidget : public QWidget
{
    Q_OBJECT
    Q_PROPERTY(double opacity READ windowOpacity WRITE setWindowOpacity)

public:
    explicit CopyPillWidget(QWidget *parent = nullptr);

    void showWithItem(const QVariantMap &item);
    void dismiss(bool animated = true);

signals:
    void clicked();

protected:
    void mousePressEvent(QMouseEvent *event) override;
    void paintEvent(QPaintEvent *event) override;

private:
    void setupUi();
    void animateIn();
    void animateOut();

    QLabel *m_iconLabel = nullptr;
    QLabel *m_textLabel = nullptr;
    QLabel *m_sourceLabel = nullptr;
    QTimer *m_autoHideTimer = nullptr;
    QPropertyAnimation *m_fadeAnim = nullptr;
    bool m_dismissing = false;
};
