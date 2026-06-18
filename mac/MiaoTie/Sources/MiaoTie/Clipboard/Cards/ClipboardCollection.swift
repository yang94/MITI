import AppKit
import SwiftUI

// MARK: - Card Collection View (optimized NSCollectionView)

/// NSCollectionView subclass that delegates scroll events to the enclosing ScrollView.
final class CardCollectionView: NSCollectionView {

    override func scrollWheel(with event: NSEvent) {
        if let sv = enclosingScrollView {
            sv.scrollWheel(with: event)
        } else {
            super.scrollWheel(with: event)
        }
    }

    override func layout() {
        super.layout()
        if let layout = collectionViewLayout as? NSCollectionViewFlowLayout {
            let contentSize = layout.collectionViewContentSize
            if frame.size != contentSize {
                frame.size = contentSize
            }
        }
    }
}

// MARK: - Pan Scroll View

/// NSScrollView configured for horizontal card strip: no scrollers, no elasticity,
/// supports mouse-drag-to-scroll via gesture recognizer.
final class PanScrollView: NSScrollView {
    override var mouseDownCanMoveWindow: Bool { false }

    override init(frame: NSRect) {
        super.init(frame: frame)
        hasHorizontalScroller = false
        hasVerticalScroller = false
        autohidesScrollers = true
        scrollerStyle = .overlay
        horizontalScrollElasticity = .none
        verticalScrollElasticity = .none
        scrollsDynamically = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func scrollWheel(with event: NSEvent) {
        // Mouse wheel → deltaY; trackpad horizontal swipe → deltaX.
        // Use whichever axis has the larger magnitude so both input methods work.
        let delta = abs(event.deltaY) > abs(event.deltaX) ? event.deltaY : event.deltaX
        let currentOrigin = contentView.bounds.origin
        var newOriginX = currentOrigin.x - delta * 12
        if let doc = documentView {
            let maxScrollX = max(0, doc.frame.width - contentView.bounds.width)
            newOriginX = max(0, min(newOriginX, maxScrollX))
        }
        contentView.setBoundsOrigin(NSPoint(x: newOriginX, y: currentOrigin.y))
        NotificationCenter.default.post(name: .miaoTieCardStripDidScroll, object: self)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        horizontalScroller?.isHidden = true
        verticalScroller?.isHidden = true
    }

    override func tile() {
        super.tile()
        horizontalScroller?.isHidden = true
        verticalScroller?.isHidden = true
        if let doc = documentView {
            if doc.frame.width < contentView.bounds.width {
                doc.frame.size.width = contentView.bounds.width
            }
        }
    }
}

// MARK: - Scroll-Forwarding Container

/// Plain NSView that forwards scroll-wheel events to the enclosing PanScrollView.
/// SwiftUI's NSHostingView sometimes swallows scrollWheel before it reaches
/// NSViewRepresentable subviews — this catches and redirects it.
final class ScrollForwardingView: NSView {
    weak var targetScrollView: NSScrollView?

    override func scrollWheel(with event: NSEvent) {
        if let sv = targetScrollView {
            sv.scrollWheel(with: event)
        } else {
            super.scrollWheel(with: event)
        }
    }
}

// MARK: - Clipboard Collection (NSViewRepresentable)

/// SwiftUI wrapper for the NSCollectionView-based horizontal card strip.
/// Provides native scroll performance and O(visible) memory via cell reuse.
struct ClipboardCollection: NSViewRepresentable {
    let items: [ClipboardItem]
    let selectedIndex: Int
    let onSelect: (ClipboardItem) -> Void
    let onDelete: (ClipboardItem) -> Void
    let onShare: (ClipboardItem) -> Void
    let onNavigate: (Int) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> NSView {
        context.coordinator.setup()
        return context.coordinator.container
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.update(
            items: items,
            selectedIndex: selectedIndex,
            onSelect: onSelect,
            onDelete: onDelete,
            onShare: onShare,
            onNavigate: onNavigate
        )
    }

    // MARK: - Coordinator

    final class Coordinator: NSObject, NSCollectionViewDataSource, NSGestureRecognizerDelegate {
        var items: [ClipboardItem] = []
        private var previousSelectedIndex: Int = 0
        var onSelect: (ClipboardItem) -> Void = { _ in }
        var onDelete: (ClipboardItem) -> Void = { _ in }
        var onShare: (ClipboardItem) -> Void = { _ in }
        var onNavigate: (Int) -> Void = { _ in }

        let container = ScrollForwardingView()
        private var scrollView: NSScrollView!
        private var collectionView: NSCollectionView!

        func setup() {
            let layout = NSCollectionViewFlowLayout()
            layout.scrollDirection = .horizontal
            layout.itemSize = NSSize(width: 160, height: 165)
            layout.minimumLineSpacing = 16
            layout.sectionInset = NSEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)

            let cv = CardCollectionView()
            cv.collectionViewLayout = layout
            cv.dataSource = self
            cv.isSelectable = false
            cv.backgroundColors = [.clear]
            cv.register(ClipboardCardCell.self, forItemWithIdentifier: cardCellID)

            let sv = PanScrollView(frame: .zero)
            sv.documentView = cv
            sv.drawsBackground = false
            sv.backgroundColor = .clear
            sv.borderType = .noBorder
            sv.contentView.wantsLayer = true
            sv.contentView.layer?.masksToBounds = false
            sv.contentView.drawsBackground = false
            sv.translatesAutoresizingMaskIntoConstraints = false

            let panGR = NSPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
            panGR.delaysPrimaryMouseButtonEvents = false
            panGR.delegate = self
            sv.addGestureRecognizer(panGR)

            container.addSubview(sv)
            NSLayoutConstraint.activate([
                sv.topAnchor.constraint(equalTo: container.topAnchor),
                sv.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                sv.trailingAnchor.constraint(equalTo: container.trailingAnchor),
                sv.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            ])

            self.scrollView = sv
            self.collectionView = cv
            container.targetScrollView = sv
        }

        @objc private func handlePan(_ gr: NSPanGestureRecognizer) {
            guard let sv = scrollView else { return }
            let cv = sv.contentView

            switch gr.state {
            case .began, .changed:
                let delta = gr.translation(in: sv)
                gr.setTranslation(.zero, in: sv)

                var origin = cv.bounds.origin
                origin.x -= delta.x

                if let doc = sv.documentView {
                    let maxScrollX = max(0, doc.frame.width - cv.bounds.width)
                    origin.x = max(0, min(origin.x, maxScrollX))
                }

                cv.setBoundsOrigin(origin)
                NotificationCenter.default.post(name: .miaoTieCardStripDidScroll, object: sv)
            case .ended, .cancelled, .failed:
                break
            default:
                break
            }
        }

        // MARK: - NSGestureRecognizerDelegate

        func gestureRecognizerShouldBegin(_ gestureRecognizer: NSGestureRecognizer) -> Bool {
            return true
        }

        func gestureRecognizer(_ gestureRecognizer: NSGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: NSGestureRecognizer) -> Bool {
            return true
        }

        // MARK: - Update

        func update(
            items: [ClipboardItem],
            selectedIndex: Int,
            onSelect: @escaping (ClipboardItem) -> Void,
            onDelete: @escaping (ClipboardItem) -> Void,
            onShare: @escaping (ClipboardItem) -> Void,
            onNavigate: @escaping (Int) -> Void
        ) {
            let itemsChanged = self.items.map(\.id) != items.map(\.id)
            let selChanged = previousSelectedIndex != selectedIndex

            let oldIds = self.items.map(\.id)
            let newIds = items.map(\.id)

            self.items = items
            previousSelectedIndex = selectedIndex
            self.onSelect = onSelect
            self.onDelete = onDelete
            self.onShare = onShare
            self.onNavigate = onNavigate

            if itemsChanged {
                let oldSet = Set(oldIds)
                let newSet = Set(newIds)

                // When the set of item IDs hasn't changed, skip the collection
                // view reload entirely: clipboard items are immutable so cell
                // content is never stale.  This also avoids a layout-constraint
                // crash triggered by reloadItems(at:) inside CardCollectionView's
                // layout() override.
                if oldSet == newSet {
                    // No reload needed — just refresh selection below
                } else if oldIds.count + 1 == newIds.count,
                   let newTop = newIds.first, !oldSet.contains(newTop),
                   Array(newIds.dropFirst()) == oldIds {
                    collectionView.insertItems(at: Set([IndexPath(item: 0, section: 0)]))
                    collectionView.layoutSubtreeIfNeeded()
                } else {
                    collectionView.collectionViewLayout?.invalidateLayout()
                    collectionView.reloadData()
                    collectionView.layoutSubtreeIfNeeded()
                }
                scrollView.tile()
                refreshVisibleCellSelection()
                scrollToItem(at: selectedIndex, animated: false)
            } else if selChanged {
                refreshVisibleCellSelection()
                scrollToItem(at: selectedIndex, animated: true)
            }
        }

        // MARK: - Scroll

        private func scrollToItem(at index: Int, animated: Bool) {
            guard let sv = scrollView,
                  index >= 0, index < items.count,
                  let layout = collectionView.collectionViewLayout as? NSCollectionViewFlowLayout,
                  let attrs = layout.layoutAttributesForItem(at: IndexPath(item: index, section: 0))
            else { return }

            let itemLeft = attrs.frame.minX
            let itemRight = attrs.frame.maxX
            let visibleWidth = sv.contentView.bounds.width
            let docWidth = collectionView.frame.width

            let padding: CGFloat = 60
            var targetX: CGFloat
            if itemLeft < sv.contentView.bounds.origin.x {
                targetX = max(0, itemLeft - padding)
            } else if itemRight > sv.contentView.bounds.origin.x + visibleWidth {
                targetX = min(max(0, docWidth - visibleWidth), itemRight - visibleWidth + padding)
            } else {
                return  // Already fully visible — no scroll, preserves cursor position for double-click
            }

            let newOrigin = NSPoint(x: targetX, y: 0)
            if animated {
                NSAnimationContext.runAnimationGroup { ctx in
                    ctx.duration = 0.2
                    ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                    sv.contentView.animator().setBoundsOrigin(newOrigin)
                }
            } else {
                sv.contentView.setBoundsOrigin(newOrigin)
            }
        }

        private func refreshVisibleCellSelection() {
            let visible = collectionView.indexPathsForVisibleItems()
            for indexPath in visible {
                guard let cell = collectionView.item(at: indexPath) as? ClipboardCardCell else { continue }
                let shouldSelect = indexPath.item == previousSelectedIndex
                if cell.isCardSelected != shouldSelect {
                    cell.isCardSelected = shouldSelect
                }
            }
        }

        // MARK: - NSCollectionViewDataSource

        func collectionView(_ collectionView: NSCollectionView, numberOfItemsInSection section: Int) -> Int {
            items.count
        }

        func collectionView(
            _ collectionView: NSCollectionView,
            itemForRepresentedObjectAt indexPath: IndexPath
        ) -> NSCollectionViewItem {
            let cell = collectionView.makeItem(
                withIdentifier: cardCellID,
                for: indexPath
            ) as! ClipboardCardCell
            let item = items[indexPath.item]
            cell.clipboardItem = item
            cell.isCardSelected = indexPath.item == previousSelectedIndex
            cell.onCardTap = { [weak self] in
                self?.onSelect(item)
            }
            cell.onCardSingleClick = { [weak self] in
                self?.onNavigate(indexPath.item)
            }
            cell.onCardDelete = { [weak self] in
                self?.onDelete(item)
            }
            cell.onCardShare = { [weak self] in
                self?.onShare(item)
            }
            return cell
        }
    }
}
