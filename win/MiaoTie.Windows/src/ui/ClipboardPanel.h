#pragma once

#include "models/ClipboardItem.h"
#include "models/FilterGroup.h"
#include <QWidget>
#include <QLineEdit>
#include <QPushButton>
#include <QComboBox>
#include <QStackedWidget>
#include <QVBoxLayout>
#include <QPropertyAnimation>

class ClipboardListView;
class ClipboardManager;
class SearchService;
class ImagePreview;
class CodePreview;
class MarkdownPreview;
class WebPreview;
class AddressMapPreview;

/// Main clipboard panel window — search + filter + list + preview
class ClipboardPanel : public QWidget
{
    Q_OBJECT
    Q_PROPERTY(int panelWidth READ panelWidth WRITE setPanelWidth)

public:
    explicit ClipboardPanel(QWidget *parent = nullptr);
    ~ClipboardPanel() override;

    void showPanel();
    void hidePanel();
    int panelWidth() const { return m_panelWidth; }
    void setPanelWidth(int w);

signals:
    void dismissed();
    void itemSelected(const QVariantMap &item);
    void settingsRequested();

protected:
    void keyPressEvent(QKeyEvent *event) override;
    void paintEvent(QPaintEvent *event) override;
    bool event(QEvent *event) override;
    void showEvent(QShowEvent *event) override;

private:
    void setupUi();
    void setupAcrylicBackground();
    void loadItems();
    void updatePreview(const ClipboardItem &item);
    void applyFilter();
    void selectIndex(int index);

    // UI components
    QLineEdit *m_searchBox = nullptr;
    QComboBox *m_filterCombo = nullptr;
    QComboBox *m_sourceCombo = nullptr;
    QPushButton *m_settingsButton = nullptr;
    ClipboardListView *m_listView = nullptr;
    QStackedWidget *m_previewStack = nullptr;
    QWidget *m_previewEmpty = nullptr;

    // Previews
    ImagePreview *m_imagePreview = nullptr;
    CodePreview *m_codePreview = nullptr;
    MarkdownPreview *m_markdownPreview = nullptr;
    WebPreview *m_webPreview = nullptr;
    AddressMapPreview *m_addressPreview = nullptr;

    // Services
    ClipboardManager *m_clipboardManager = nullptr;
    SearchService *m_searchService = nullptr;

    // State
    SearchFilter m_filter;
    QList<ClipboardItem> m_filteredItems;
    int m_selectedIndex = -1;
    int m_panelWidth = 420;
    bool m_compact = true;
    bool m_initialized = false;
};
