#if os(iOS)
    import SwiftUI

    /// Moves a `List` by a distance, which SwiftUI has no way to.
    @MainActor
    final class ListScroller {
        weak var probe: UIView?

        func scroll(by distance: CGFloat) {
            guard let list, abs(distance) > 0.5 else { return }
            let start = -list.adjustedContentInset.top
            let end = max(list.contentSize.height + list.adjustedContentInset.bottom - list.bounds.height, start)
            list.contentOffset.y = min(max(list.contentOffset.y + distance, start), end)
        }

        /// The nearest one to the probe, which sits behind it.
        private var list: UICollectionView? {
            var ancestor = probe?.superview
            while let next = ancestor {
                if let list = Self.list(in: next) { return list }
                ancestor = next.superview
            }
            return nil
        }

        private static func list(in view: UIView) -> UICollectionView? {
            if let list = view as? UICollectionView { return list }
            for subview in view.subviews {
                if let list = list(in: subview) { return list }
            }
            return nil
        }
    }

    /// Behind the list, to find it by.
    struct ListScrollerProbe: UIViewRepresentable {
        let scroller: ListScroller

        func makeUIView(context: Context) -> UIView {
            let view = UIView()
            view.isUserInteractionEnabled = false
            return view
        }

        func updateUIView(_ view: UIView, context: Context) { scroller.probe = view }
    }
#endif
