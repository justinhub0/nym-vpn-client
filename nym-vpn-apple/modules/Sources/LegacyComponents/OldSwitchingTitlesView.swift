import Combine
import Foundation
import SwiftUI

/// Vertically stacked title + subtitle that auto-advances through a list of
/// pairs every two seconds. Invokes `onDidFinishAnimating` when the cycle
/// returns to the first pair (i.e. one full pass has completed).
///
/// Ported from `UIComponents/SwitchingTitleSubtitle/SwitchingTitlesView.swift`.
public struct OldSwitchingTitlesView: View {
    private let pairs: [(title: String, subtitle: String)]
    private let onDidFinishAnimating: () -> Void
    private let timerDidTick: () -> Void

    @State private var currentIndex = 0
    @State private var timerCancellable: AnyCancellable?

    public init(
        pairs: [(String, String)],
        onDidFinishAnimating: @escaping () -> Void = {},
        timerDidTick: @escaping () -> Void = {}
    ) {
        self.pairs = pairs.map { (title: $0.0, subtitle: $0.1) }
        self.onDidFinishAnimating = onDidFinishAnimating
        self.timerDidTick = timerDidTick
    }

    public var body: some View {
        VStack(alignment: .center, spacing: 16) {
            Text(pairs[currentIndex].title)
                .font(.custom("LabGrotesque-Regular", size: 20, relativeTo: .title3))
                .kerning(1)
                .foregroundStyle(OldNymColor.primaryText)
                .multilineTextAlignment(.center)

            Text(pairs[currentIndex].subtitle)
                .font(.custom("LabGrotesque-Regular", size: 14, relativeTo: .callout))
                .kerning(0.28)
                .foregroundStyle(OldNymColor.secondaryText)
                .multilineTextAlignment(.center)
        }
        .onAppear {
            startTimer()
        }
        .onDisappear {
            stopTimer()
        }
    }
}

private extension OldSwitchingTitlesView {
    func startTimer() {
        stopTimer()

        timerCancellable = Timer.publish(every: 2.0, on: .main, in: .common)
            .autoconnect()
            .sink { _ in
                advanceIndex()
                timerDidTick()
            }
    }

    func stopTimer() {
        timerCancellable?.cancel()
        timerCancellable = nil
    }

    func advanceIndex() {
        let nextIndex = currentIndex + 1
        if nextIndex < pairs.count {
            currentIndex = nextIndex
        } else {
            currentIndex = 0
            onDidFinishAnimating()
        }
    }
}
