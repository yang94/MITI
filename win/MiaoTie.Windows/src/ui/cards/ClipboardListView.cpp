#include "ClipboardListView.h"
#include "ClipboardCard.h"
#include "design/DesignTokens.h"

#include <QKeyEvent>
#include <QScrollBar>

ClipboardListView::ClipboardListView(QWidget *parent)
    : QScrollArea(parent)
{
    setWidgetResizable(true);
    setHorizontalScrollBarPolicy(Qt::ScrollBarAlwaysOff);
    setVerticalScrollBarPolicy(Qt::ScrollBarAsNeeded);
    setFrameShape(QFrame::NoFrame);

    m_container = new QWidget(this);
    m_layout = new QVBoxLayout(m_container);
    m_layout->setContentsMargins(0, 4, 0, 4);
    m_layout->setSpacing(0);
    m_layout->addStretch();

    setWidget(m_container);
}

void ClipboardListView::setItems(const QList<ClipboardItem> &items)
{
    m_items = items;
    rebuildCards();
}

void ClipboardListView::setFilter(const SearchFilter &filter)
{
    m_filter = filter;
    rebuildCards();
}

void ClipboardListView::setHighlightQuery(const QString &query)
{
    m_highlightQuery = query;
    for (auto *card : m_cards) {
        card->setHighlightQuery(query);
    }
}

void ClipboardListView::setSelectedIndex(int index)
{
    if (index >= 0 && index < m_cards.size()) {
        m_selectedIndex = index;
        updateSelection();
        // Scroll to card
        auto *card = m_cards[index];
        ensureWidgetVisible(card, 0, 20);
    }
}

ClipboardItem ClipboardListView::currentItem() const
{
    if (m_selectedIndex >= 0 && m_selectedIndex < m_items.size()) {
        return m_items[m_selectedIndex];
    }
    return {};
}

void ClipboardListView::rebuildCards()
{
    // Clear old cards
    for (auto *card : m_cards) {
        m_layout->removeWidget(card);
        card->deleteLater();
    }
    m_cards.clear();

    // Stretch at end
    if (m_layout->count() > 0) {
        m_layout->removeItem(m_layout->itemAt(m_layout->count() - 1));
    }

    // Filter items
    QList<ClipboardItem> filtered;
    for (const auto &item : m_items) {
        if (m_filter.categoryFilter != ContentCategory::Unknown &&
            item.type != m_filter.categoryFilter) continue;
        if (!m_filter.searchText.isEmpty() &&
            !item.content.contains(m_filter.searchText, Qt::CaseInsensitive)) continue;
        filtered.append(item);
    }

    // Create cards (limit to 200 for performance)
    int count = qMin(filtered.size(), 200);
    for (int i = 0; i < count; ++i) {
        auto *card = new ClipboardCard(filtered[i], m_container);
        card->setIndex(i);

        connect(card, &ClipboardCard::clicked, this, [this, card]() {
            emit itemClicked(card->item());
        });
        connect(card, &ClipboardCard::deleteRequested, this, &ClipboardListView::itemDeleteRequested);

        m_cards.append(card);
        m_layout->addWidget(card);
    }

    m_layout->addStretch();
    m_container->adjustSize();

    if (!filtered.isEmpty()) {
        m_selectedIndex = 0;
        updateSelection();
    }
}

void ClipboardListView::updateSelection()
{
    for (int i = 0; i < m_cards.size(); ++i) {
        m_cards[i]->setSelected(i == m_selectedIndex);
    }
}

void ClipboardListView::keyPressEvent(QKeyEvent *event)
{
    switch (event->key()) {
    case Qt::Key_Down:
    case Qt::Key_J:
        if (m_selectedIndex < m_cards.size() - 1) {
            m_selectedIndex++;
            updateSelection();
            ensureWidgetVisible(m_cards[m_selectedIndex], 0, 20);
        }
        break;
    case Qt::Key_Up:
    case Qt::Key_K:
        if (m_selectedIndex > 0) {
            m_selectedIndex--;
            updateSelection();
            ensureWidgetVisible(m_cards[m_selectedIndex], 0, 20);
        }
        break;
    case Qt::Key_Return:
    case Qt::Key_Enter:
        if (m_selectedIndex >= 0 && m_selectedIndex < m_items.size()) {
            emit itemClicked(m_items[m_selectedIndex]);
        }
        break;
    case Qt::Key_Escape:
        parentWidget()->parentWidget()->hide();
        break;
    default:
        QScrollArea::keyPressEvent(event);
        break;
    }
}

void ClipboardListView::wheelEvent(QWheelEvent *event)
{
    QScrollArea::wheelEvent(event);
}
