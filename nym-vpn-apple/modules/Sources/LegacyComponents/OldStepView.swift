import Foundation
import SwiftUI

/// Animated horizontal step indicator. Renders `stepCount` rounded-rect
/// segments and fills them left-to-right as `currentStep` advances.
///
/// Ported from `UIComponents/StepsView/StepView.swift`.
public struct OldStepView: View {
    private let perStepDuration: Double = 0.3

    let stepCount: Int
    let currentStep: Int

    @State private var displayedStep: Int = 0
    @State private var animationTask: Task<Void, Never>?

    public init(stepCount: Int, currentStep: Int) {
        self.stepCount = stepCount
        self.currentStep = currentStep
    }

    public var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<max(stepCount, 0), id: \.self) { zeroBasedIndex in
                let index = zeroBasedIndex + 1

                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(OldNymColor.elevation)

                    RoundedRectangle(cornerRadius: 4)
                        .fill(OldNymColor.accent)
                        .scaleEffect(
                            x: index <= displayedStep ? 1 : 0,
                            y: 1,
                            anchor: .leading
                        )
                }
                .frame(maxWidth: .infinity, minHeight: 4, maxHeight: 4)
            }
        }
        .onAppear {
            runInitialFill(to: clamped(currentStep))
        }
        .onChange(of: currentStep) { oldValue, newValue in
            let old = clamped(oldValue)
            let new = clamped(newValue)

            if new > old {
                runForwardFill(from: displayedStep, to: new)
            } else {
                animationTask?.cancel()
                withAnimation(.linear(duration: perStepDuration)) {
                    displayedStep = new
                }
            }
        }
        .onDisappear {
            animationTask?.cancel()
        }
    }
}

private extension OldStepView {
    func clamped(_ value: Int) -> Int {
        min(max(value, 0), stepCount)
    }

    func runInitialFill(to target: Int) {
        animationTask?.cancel()
        displayedStep = 0

        animationTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.3))
            guard target > 0 else { return }
            for step in 1...target {
                guard !Task.isCancelled else { return }

                withAnimation(.linear(duration: perStepDuration)) {
                    displayedStep = step
                }
                try? await Task.sleep(for: .seconds(0.3))
            }
        }
    }

    func runForwardFill(from current: Int, to target: Int) {
        guard target > current else { return }
        animationTask?.cancel()
        animationTask = Task { @MainActor in
            let start = min(max(displayedStep, current), target)

            for step in (start + 1)...target {
                guard !Task.isCancelled else { return }

                withAnimation(.linear(duration: perStepDuration)) {
                    displayedStep = step
                }

                try? await Task.sleep(for: .seconds(1))
            }
        }
    }
}
