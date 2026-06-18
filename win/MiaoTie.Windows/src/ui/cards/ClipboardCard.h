#pragma once

#include "models/ClipboardItem.h"
#include <QWidget>
#include <QLabel>
#include <QPushButton>

/// A single clipboard history card in the list
class ClipboardCard : public QWidget
{
    Q_OBJECT

public:
    explicit ClipboardCard(const ClipboardItem &item, QWidget *parent = nullptr);

    void setItem(const ClipboardItem &item);
    ClipboardItem item() const { return m_item; }

    void setSelected(bool selected);
    bool isSelected() const { return m_selected; }

    void setHighlightQuery(const QString &query);
    void setIndex(int index) { m_index = index; updateShortcutLabel(); }

signals:
    void clicked();
    void deleteRequested(const QUuid &id);

protected:
    void mousePressEvent(QMouseEvent *event) override;
    void enterEvent(QEnterEvent *event) override;
    void leaveEvent(QEvent *event) override;
    void paintEvent(QPaintEvent *event) override;
    void resizeEvent(QResizeEvent *event) override;

private:
    void updateShortcutLabel();
    void setupUi();

    ClipboardItem m_item;
    bool m_selected = false;
    bool m_hovered = false;
    int m_index = -1;
    QString m_highlightQuery;

    QLabel *m_typeIcon = nullptr;
    QLabel *m_contentLabel = nullptr;
    QLabel *m_sourceLabel = nullptr;
    QLabel *m_timeLabel = nullptr;
    QLabel *m_shortcutLabel = nullptr;
    QPushButton *m_deleteButton = nullptr;
};
