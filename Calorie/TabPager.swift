//
//  TabPager.swift
//  Calorie
//
//  Today and Weight side by side, so a sideways swipe slides between them.
//

import SwiftUI

/// How far the pages have slid: 0 on Today, 1 on Weight. Kept apart so sliding only redraws the tab highlight.
@Observable
final class PagerPosition {
    var progress: CGFloat = 0
}

struct TabPager<Today: View, Weight: View>: View {
    @Binding var tab: AppTab
    let position: PagerPosition
    @ViewBuilder var today: Today
    @ViewBuilder var weight: Weight
    @State private var isSliding = false

    var body: some View {
        GeometryReader { geometry in
            // Pages fill the whole screen, and get the clock and home indicator margins back by hand:
            // a sideways scroll view doesn't pass them on.
            let insets = geometry.safeAreaInsets
            let size = CGSize(width: geometry.size.width + insets.leading + insets.trailing,
                              height: geometry.size.height + insets.top + insets.bottom)
            ScrollView(.horizontal) {
                HStack(spacing: 0) {
                    TabPage(isSelected: tab == .today, size: size, insets: insets) { today }.id(AppTab.today)
                    TabPage(isSelected: tab == .weight, size: size, insets: insets) { weight }.id(AppTab.weight)
                }
                .scrollTargetLayout()
                .background { RightwardSwipes() }
            }
            .contentMargins(0, for: .scrollContent)
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: Binding { tab } set: { if let page = $0 { tab = page } })
            .scrollIndicators(.hidden)
            .onScrollGeometryChange(for: CGFloat.self) { scroll in
                scroll.containerSize.width > 0 ? min(max(scroll.contentOffset.x / scroll.containerSize.width, 0), 1) : 0
            } action: { _, progress in
                position.progress = progress
            }
            // A touch during a slide can cancel it, leaving the other page showing. Match the tab to
            // what's on screen once things settle, or tapping it again would do nothing.
            .onScrollPhaseChange { _, phase in
                isSliding = phase != .idle
                if !isSliding { matchTabToPage() }
            }
            .task(id: tab) {
                try? await Task.sleep(for: .seconds(0.6))
                if !Task.isCancelled, !isSliding { matchTabToPage() }
            }
            .ignoresSafeArea()
        }
        .ignoresSafeArea(.keyboard)
    }

    private func matchTabToPage() {
        let page: AppTab = position.progress < 0.5 ? .today : .weight
        if page != tab { tab = page }
    }
}

private struct TabPage<Content: View>: View {
    let isSelected: Bool
    let size: CGSize
    let insets: EdgeInsets
    @ViewBuilder var content: Content

    var body: some View {
        content
            .safeAreaPadding(insets)
            .frame(width: size.width, height: size.height)
            .clipped()
            // VoiceOver reads only the page that's showing.
            .accessibilityHidden(!isSelected)
    }
}

/// Leaves rightward swipes on the first page to the page itself. There's nothing to slide to on that side,
/// and otherwise the pager would swallow the swipe that shows a meal's buttons.
private struct RightwardSwipes: UIViewRepresentable {
    func makeUIView(context: Context) -> Finder { Finder() }
    func updateUIView(_ view: Finder, context: Context) {}

    /// Sits inside the pager to find its scroll view, then makes sliding wait for the check below.
    final class Finder: UIView, UIGestureRecognizerDelegate {
        private let gate = UIPanGestureRecognizer()
        private weak var pager: UIScrollView?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil, pager == nil else { return }
            var ancestor = superview
            while let view = ancestor, !(view is UIScrollView) { ancestor = view.superview }
            guard let scroll = ancestor as? UIScrollView else { return }
            pager = scroll
            gate.delegate = self
            gate.cancelsTouchesInView = false
            scroll.addGestureRecognizer(gate)
            scroll.panGestureRecognizer.require(toFail: gate)
        }

        override func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard recognizer === gate, let pager else { return true }
            let velocity = gate.velocity(in: pager)
            return pager.contentOffset.x < 1 && velocity.x > abs(velocity.y)
        }

        func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            // Everything but sliding can carry on alongside.
            other !== pager?.panGestureRecognizer
        }
    }
}
