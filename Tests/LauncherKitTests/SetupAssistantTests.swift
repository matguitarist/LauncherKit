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
}
