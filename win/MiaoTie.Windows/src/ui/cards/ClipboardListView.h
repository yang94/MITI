#pragma once

#include "models/ClipboardItem.h"
#include "models/FilterGroup.h"
#include <QScrollArea>
#include <QVBoxLayout>
#include <QList>

class ClipboardCard;
class SearchService;

/// Scrollable list of clipboard cards with virtualized rendering
class ClipboardListView : public QScrollArea
{
    Q_OBJECT

public:
    explicit ClipboardListView(QWidget *parent = nullptr);

    void setItems(const QList<ClipboardItem> &items);
    void setFilter(const SearchFilter &filter);
    void setHighlightQuery(const QString &query);
    void setSelectedIndex(int index);
    int selectedIndex() const { return m_selectedIndex; }

    ClipboardItem currentItem() const;

signals:
    void itemClicked(const ClipboardItem &item);
    void itemDeleteRequested(const QUuid &id);

protected:
    void keyPressEvent(QKeyEvent *event) override;
    void wheelEvent(QWheelEvent *event) override;

private:
    void rebuildCards();
    void updateSelection();

    QWidget *m_container = nullptr;
    QVBoxLayout *m_layout = nullptr;
    QList<ClipboardCard *> m_cards;
    QList<ClipboardItem> m_items;
    SearchFilter m_filter;
    QString m_highlightQuery;
    int m_selectedIndex = -1;
};
