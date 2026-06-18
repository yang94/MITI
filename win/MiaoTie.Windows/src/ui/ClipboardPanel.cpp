#include "ClipboardPanel.h"
#include "cards/ClipboardListView.h"
#include "preview/ImagePreview.h"
#include "preview/CodePreview.h"
#include "preview/MarkdownPreview.h"
#include "preview/WebPreview.h"
#include "preview/AddressMapPreview.h"
#include "services/ClipboardManager.h"
#include "services/SearchService.h"
#include "settings/SettingsManager.h"
#include "design/DesignTokens.h"

#include <QHBoxLayout>
#include <QVBoxLayout>
#include <QKeyEvent>
#include <QPainter>
#include <QPainterPath>
#include <QScreen>
#include <QGuiApplication>
#include <QGraphicsDropShadowEffect>

#ifdef Q_OS_WIN
#include <Windows.h>
#include <dwmapi.h>
#pragma comment(lib, "dwmapi.lib")
#endif

ClipboardPanel::ClipboardPanel(QWidget *parent)
    : QWidget(parent, Qt::Tool | Qt::FramelessWindowHint | Qt::WindowStaysOnTopHint)
{
    setAttribute(Qt::WA_TranslucentBackground);
    setAttribute(Qt::WA_ShowWithoutActivating); // Don't steal focus from current app
    setMinimumSize(DesignTokens::PanelCompactWidth, 300);
    resize(DesignTokens::PanelCompactWidth, DesignTokens::PanelMaxHeight);

    m_clipboardManager = ClipboardManager::instance();
    m_searchService = new SearchService(this);

    setupUi();
    setupAcrylicBackground();
}

ClipboardPanel::~ClipboardPanel() = default;

void ClipboardPanel::setupUi()
{
    auto *rootLayout = new QVBoxLayout(this);
    rootLayout->setContentsMargins(0, 0, 0, 0);
    rootLayout->setSpacing(0);

    // ---- Glass container (rounded) ----
    auto *container = new QWidget(this);
    container->setObjectName("panelContainer");
    auto *mainLayout = new QVBoxLayout(container);
    mainLayout->setContentsMargins(0, 0, 0, 0);
    mainLayout->setSpacing(0);

    // ---- Top bar: Search + Filters ----
    auto *topBar = new QWidget(container);
    topBar->setFixedHeight(52);
    topBar->setStyleSheet(QStringLiteral(
        "background: %1; border-radius: 0;"
    ).arg(DesignTokens::Dark::Surface));

    auto *topLayout = new QHBoxLayout(topBar);
    topLayout->setContentsMargins(16, 10, 12, 10);
    topLayout->setSpacing(8);

    // Search box
    m_searchBox = new QLineEdit(topBar);
    m_searchBox->setPlaceholderText(QStringLiteral("搜索剪贴板历史..."));
    m_searchBox->setClearButtonEnabled(true);
    m_searchBox->setStyleSheet(QStringLiteral(
        "QLineEdit {"
        "  background: %1;"
        "  color: %2;"
        "  border: 1px solid %3;"
        "  border-radius: 8px;"
        "  padding: 4px 12px;"
        "  font-size: 13px;"
        "  min-width: 140px;"
        "}"
        "QLineEdit:focus {"
        "  border: 1px solid %4;"
        "}"
    ).arg(DesignTokens::Dark::SurfaceSecondary,
          DesignTokens::Dark::TextPrimary,
          DesignTokens::Dark::Separator,
          DesignTokens::Dark::Accent));
    connect(m_searchBox, &QLineEdit::textChanged, this, &ClipboardPanel::applyFilter);

    // Category filter
    m_filterCombo = new QComboBox(topBar);
    m_filterCombo->setFixedWidth(90);
    m_filterCombo->setStyleSheet(QStringLiteral(
        "QComboBox {"
        "  background: %1;"
        "  color: %2;"
        "  border: 1px solid %3;"
        "  border-radius: 8px;"
        "  padding: 4px 8px;"
        "  font-size: 12px;"
        "}"
        "QComboBox::drop-down { border: none; }"
        "QComboBox QAbstractItemView {"
        "  background: %1;"
        "  color: %2;"
        "  border: 1px solid %3;"
        "  selection-background-color: %4;"
        "}"
    ).arg(DesignTokens::Dark::SurfaceSecondary,
          DesignTokens::Dark::TextPrimary,
          DesignTokens::Dark::Separator,
          DesignTokens::Dark::Accent));
    for (const auto &f : FilterGroup::allFilters()) {
        m_filterCombo->addItem(f.icon + " " + f.name, static_cast<int>(f.filterType));
    }
    connect(m_filterCombo, QOverload<int>::of(&QComboBox::currentIndexChanged),
            this, &ClipboardPanel::applyFilter);

    // Settings button
    m_settingsButton = new QPushButton(QStringLiteral("⚙"), topBar);
    m_settingsButton->setFixedSize(30, 30);
    m_settingsButton->setCursor(Qt::PointingHandCursor);
    m_settingsButton->setStyleSheet(QStringLiteral(
        "QPushButton { background: transparent; color: %1; border: none; border-radius: 6px; font-size: 16px; }"
        "QPushButton:hover { background: %2; }"
    ).arg(DesignTokens::Dark::TextTertiary, DesignTokens::Dark::SurfaceSecondary));
    connect(m_settingsButton, &QPushButton::clicked, this, &ClipboardPanel::settingsRequested);

    topLayout->addWidget(m_searchBox, 1);
    topLayout->addWidget(m_filterCombo);
    topLayout->addWidget(m_settingsButton);

    // ---- Content area: List + Preview ----
    auto *contentArea = new QWidget(container);
    auto *contentLayout = new QHBoxLayout(contentArea);
    contentLayout->setContentsMargins(0, 0, 0, 0);
    contentLayout->setSpacing(0);

    // List (left)
    m_listView = new ClipboardListView(contentArea);
    m_listView->setMinimumWidth(200);

    connect(m_listView, &ClipboardListView::itemClicked, this, [this](const ClipboardItem &item) {
        m_selectedIndex = -1;
        for (int i = 0; i < m_filteredItems.size(); ++i) {
            if (m_filteredItems[i].id == item.id) {
                m_selectedIndex = i;
                break;
            }
        }
        updatePreview(item);

        QVariantMap map;
        map["id"] = item.id.toString(QUuid::WithoutBraces);
        map["content"] = item.content;
        map["type"] = static_cast<int>(item.type);
        emit itemSelected(map);
    });

    connect(m_listView, &ClipboardListView::itemDeleteRequested, this, [this](const QUuid &id) {
        m_clipboardManager->deleteItem(id);
        loadItems();
    });

    // Preview stack (right)
    m_previewStack = new QStackedWidget(contentArea);
    m_previewStack->setMinimumWidth(240);
    m_previewStack->hide(); // Hidden in compact mode

    // Empty preview
    m_previewEmpty = new QWidget(m_previewStack);
    m_previewEmpty->setStyleSheet(QStringLiteral(
        "background: %1;"
    ).arg(DesignTokens::Dark::Surface));
    auto *emptyLayout = new QVBoxLayout(m_previewEmpty);
    auto *emptyLabel = new QLabel(QStringLiteral("⌘1-9 快速选择\nEnter 粘贴\n← → 上下切换\n双击 Ctrl 呼出"), m_previewEmpty);
    emptyLabel->setAlignment(Qt::AlignCenter);
    emptyLabel->setStyleSheet(QStringLiteral("color: %1; font-size: 13px; background: transparent;").arg(DesignTokens::Dark::TextTertiary));
    emptyLayout->addWidget(emptyLabel);

    // Previews
    m_imagePreview = new ImagePreview(m_previewStack);
    m_codePreview = new CodePreview(m_previewStack);
    m_markdownPreview = new MarkdownPreview(m_previewStack);
    m_webPreview = new WebPreview(m_previewStack);
    m_addressPreview = new AddressMapPreview(m_previewStack);

    m_previewStack->addWidget(m_previewEmpty);       // 0
    m_previewStack->addWidget(m_imagePreview);        // 1
    m_previewStack->addWidget(m_codePreview);          // 2
    m_previewStack->addWidget(m_markdownPreview);      // 3
    m_previewStack->addWidget(m_webPreview);           // 4
    m_previewStack->addWidget(m_addressPreview);       // 5

    contentLayout->addWidget(m_listView, m_compact ? 1 : 0);
    contentLayout->addWidget(m_previewStack, m_compact ? 0 : 1);

    mainLayout->addWidget(topBar);
    mainLayout->addWidget(contentArea, 1);

    // ---- Bottom bar ----
    auto *bottomBar = new QWidget(container);
    bottomBar->setFixedHeight(32);
    bottomBar->setStyleSheet(QStringLiteral(
        "background: %1; border-top: 1px solid %2;"
    ).arg(DesignTokens::Dark::Surface, DesignTokens::Dark::Separator));

    auto *bottomLayout = new QHBoxLayout(bottomBar);
    bottomLayout->setContentsMargins(16, 0, 16, 0);
    auto *hintLabel = new QLabel(QStringLiteral("Enter 粘贴  |  双击 Ctrl 呼出  |  Esc 关闭"), bottomBar);
    hintLabel->setStyleSheet(QStringLiteral("color: %1; font-size: 11px; background: transparent;").arg(DesignTokens::Dark::TextTertiary));
    bottomLayout->addWidget(hintLabel);
    bottomLayout->addStretch();

    auto *countLabel = new QLabel(bottomBar);
    countLabel->setStyleSheet(QStringLiteral("color: %1; font-size: 11px; background: transparent;").arg(DesignTokens::Dark::TextTertiary));
    connect(m_clipboardManager, &ClipboardManager::itemsChanged, this, [this, countLabel]() {
        countLabel->setText(QStringLiteral("%1 条记录").arg(m_clipboardManager->itemCount()));
        loadItems();
    });
    countLabel->setText(QStringLiteral("%1 条记录").arg(m_clipboardManager->itemCount()));
    bottomLayout->addWidget(countLabel);

    mainLayout->addWidget(bottomBar);

    rootLayout->addWidget(container);
}

void ClipboardPanel::setupAcrylicBackground()
{
#ifdef Q_OS_WIN
    // Enable acrylic/blur behind the window
    HWND hwnd = reinterpret_cast<HWND>(winId());

    // Set dark mode title bar
    BOOL useDark = TRUE;
    DwmSetWindowAttribute(hwnd, DWMWA_USE_IMMERSIVE_DARK_MODE, &useDark, sizeof(useDark));

    // Acrylic backdrop (Windows 10 1803+ / Windows 11)
    DWM_SYSTEMBACKDROP_TYPE backdrop = DWMSBT_MAINWINDOW; // Mica on Win11, Acrylic fallback
    DwmSetWindowAttribute(hwnd, DWMWA_SYSTEMBACKDROP_TYPE, &backdrop, sizeof(backdrop));

    // Rounded corners (Windows 11)
    DWM_WINDOW_CORNER_PREFERENCE cornerPref = DWMWCP_ROUND;
    DwmSetWindowAttribute(hwnd, DWMWA_WINDOW_CORNER_PREFERENCE, &cornerPref, sizeof(cornerPref));
#endif
}

void ClipboardPanel::showPanel()
{
    loadItems();

    // Position at center of screen
    QScreen *screen = QGuiApplication::primaryScreen();
    QRect screenRect = screen->availableGeometry();
    move((screenRect.width() - width()) / 2,
         (screenRect.height() - height()) / 2 - 40);

    show();
    raise();

    // Animate in
    setWindowOpacity(0.0);
    auto *anim = new QPropertyAnimation(this, "windowOpacity", this);
    anim->setDuration(DesignTokens::AnimDurationNormal);
    anim->setStartValue(0.0);
    anim->setEndValue(1.0);
    anim->setEasingCurve(QEasingCurve::OutCubic);
    anim->start(QAbstractAnimation::DeleteWhenStopped);

    m_searchBox->setFocus();
}

void ClipboardPanel::hidePanel()
{
    auto *anim = new QPropertyAnimation(this, "windowOpacity", this);
    anim->setDuration(DesignTokens::AnimDurationNormal);
    anim->setStartValue(windowOpacity());
    anim->setEndValue(0.0);
    anim->setEasingCurve(QEasingCurve::InCubic);
    connect(anim, &QPropertyAnimation::finished, this, &QWidget::hide);
    anim->start(QAbstractAnimation::DeleteWhenStopped);
}

void ClipboardPanel::setPanelWidth(int w)
{
    m_panelWidth = w;
    resize(w, height());
}

void ClipboardPanel::loadItems()
{
    m_filteredItems = m_clipboardManager->items();
    applyFilter();
}

void ClipboardPanel::applyFilter()
{
    SearchFilter filter;
    filter.searchText = m_searchBox->text().trimmed();
    int comboIdx = m_filterCombo->currentIndex();
    if (comboIdx >= 0) {
        filter.categoryFilter = static_cast<ContentCategory>(m_filterCombo->currentData().toInt());
    }

    m_filter = filter;
    m_listView->setItems(m_clipboardManager->items());
    m_listView->setFilter(filter);
    m_listView->setHighlightQuery(filter.searchText);
}

void ClipboardPanel::updatePreview(const ClipboardItem &item)
{
    switch (item.type) {
    case ContentCategory::Image:
        if (!item.imageData.isEmpty()) {
            m_imagePreview->setImage(item.imageData);
        } else {
            m_imagePreview->setImagePath(item.content);
        }
        m_previewStack->setCurrentIndex(1);
        break;
    case ContentCategory::Code:
    case ContentCategory::Swift:
    case ContentCategory::Ios:
    case ContentCategory::Android:
        m_codePreview->setCode(item.content);
        m_previewStack->setCurrentIndex(2);
        break;
    case ContentCategory::Markdown:
        m_markdownPreview->setMarkdown(item.content);
        m_previewStack->setCurrentIndex(3);
        break;
    case ContentCategory::URL:
        m_webPreview->setUrl(item.content);
        m_previewStack->setCurrentIndex(4);
        break;
    case ContentCategory::Address:
        m_addressPreview->setAddress(item.content);
        m_previewStack->setCurrentIndex(5);
        break;
    default:
        m_previewStack->setCurrentIndex(0);
        break;
    }

    // Expand to full width when showing preview
    if (m_compact) {
        m_compact = false;
        resize(DesignTokens::PanelFullWidth, height());
    }
}

void ClipboardPanel::selectIndex(int index)
{
    m_listView->setSelectedIndex(index);
}

void ClipboardPanel::keyPressEvent(QKeyEvent *event)
{
    // Ctrl+1..9 quick select
    if (event->modifiers() & Qt::ControlModifier) {
        int num = event->key() - Qt::Key_0;
        if (num >= 1 && num <= 9) {
            int idx = num - 1;
            if (idx < m_filteredItems.size()) {
                const auto &item = m_filteredItems[idx];
                QVariantMap map;
                map["id"] = item.id.toString(QUuid::WithoutBraces);
                map["content"] = item.content;
                map["type"] = static_cast<int>(item.type);
                emit itemSelected(map);
            }
            return;
        }
    }

    switch (event->key()) {
    case Qt::Key_Up:
        if (m_selectedIndex > 0) {
            m_selectedIndex--;
            m_listView->setSelectedIndex(m_selectedIndex);
            updatePreview(m_filteredItems[m_selectedIndex]);
        }
        break;
    case Qt::Key_Down:
        if (m_selectedIndex < m_filteredItems.size() - 1) {
            m_selectedIndex++;
            m_listView->setSelectedIndex(m_selectedIndex);
            updatePreview(m_filteredItems[m_selectedIndex]);
        }
        break;
    case Qt::Key_Return:
    case Qt::Key_Enter:
        if (m_selectedIndex >= 0 && m_selectedIndex < m_filteredItems.size()) {
            const auto &item = m_filteredItems[m_selectedIndex];
            QVariantMap map;
            map["id"] = item.id.toString(QUuid::WithoutBraces);
            map["content"] = item.content;
            map["type"] = static_cast<int>(item.type);
            emit itemSelected(map);
        }
        break;
    case Qt::Key_Escape:
        emit dismissed();
        break;
    default:
        QWidget::keyPressEvent(event);
        break;
    }
}

bool ClipboardPanel::event(QEvent *event)
{
    if (event->type() == QEvent::WindowDeactivate) {
        // Auto-hide when focus is lost
        QTimer::singleShot(100, this, [this]() {
            if (!isActiveWindow() && isVisible()) {
                emit dismissed();
            }
        });
    }
    return QWidget::event(event);
}

void ClipboardPanel::showEvent(QShowEvent *event)
{
    QWidget::showEvent(event);
    if (!m_initialized) {
        m_initialized = true;
        loadItems();
    }
}

void ClipboardPanel::paintEvent(QPaintEvent *event)
{
    Q_UNUSED(event);
    QPainter p(this);
    p.setRenderHint(QPainter::Antialiasing);

    // Glass effect background
    QColor bg(DesignTokens::Dark::Background);
    bg.setAlphaF(0.92);

    QPainterPath path;
    path.addRoundedRect(rect(), DesignTokens::RadiusLarge, DesignTokens::RadiusLarge);

    p.fillPath(path, bg);

    // Subtle border
    p.setPen(QPen(QColor(255, 255, 255, 15), 1));
    p.drawPath(path);
}
