import SwiftUI
import Testing
@testable import LauncherKitUI

@Suite("SetupAssistant")
struct SetupAssistantTests {
    let steps = [
        SetupStep(id: "rom", title: "Choose ROM", symbol: "opticaldisc"),
        SetupStep(id: "engine", title: "Install Engine", symbol: "arrow.down.circle"),
        SetupStep(id: "ra", title: "RetroAchievements", symbol: "trophy", isOptional: true),
    ]

    @Test func navigationAndOptionalStepRules() {
        var progress = SetupAssistantProgress(steps: steps)
        #expect(!progress.canGoBack)
        #expect(!progress.isLastStep)
        #expect(!progress.canAdvance(state: .pending))
        #expect(!progress.canAdvance(state: .inProgress))
        #expect(progress.canAdvance(state: .completed(detail: "Verified")))

        progress.advance()
        #expect(progress.currentIndex == 1)
        #expect(progress.canGoBack)
        #expect(!progress.isLastStep)

        progress.advance()
        #expect(progress.currentIndex == 2)
        #expect(progress.isLastStep)
        // Optional step can advance even while pending, but not while busy.
        #expect(progress.canAdvance(state: .pending))
        #expect(!progress.canAdvance(state: .inProgress))

        progress.goBack()
        #expect(progress.currentIndex == 1)
    }

    @Test func clampsOutOfRangeIndices() {
        var low = SetupAssistantProgress(steps: steps, currentIndex: -5)
        #expect(low.currentIndex == 0)
        low.goBack()
        #expect(low.currentIndex == 0)

        var high = SetupAssistantProgress(steps: steps, currentIndex: 99)
        #expect(high.currentIndex == 2)
        high.advance()
        #expect(high.currentIndex == 2)
    }

    @MainActor @Test func viewAcceptsCustomAccentAndRendersClampedIndex() {
        var index = 99
        let view = SetupAssistantView(
            steps: steps,
            currentIndex: Binding(get: { index }, set: { index = $0 }),
            accent: .yellow,
            onAccent: .black,
            stateForStep: { _ in .pending },
            onFinish: {}
        ) { step in
            Text(step.title)
        }
        let host = NSHostingView(rootView: view)
        host.layoutSubtreeIfNeeded()
        #expect(host.fittingSize.width > 0)
    }
}
