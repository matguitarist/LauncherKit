import AppShellKit
import SwiftUI

/// One step in a launcher or mod manager's Setup Assistant.
public struct SetupStep: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let symbol: String
    public let isOptional: Bool

    public init(id: String, title: String, subtitle: String = "", symbol: String, isOptional: Bool = false) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.symbol = symbol
        self.isOptional = isOptional
    }
}

/// Live status of one setup step.
public enum SetupStepState: Equatable, Sendable {
    case pending
    case inProgress
    case completed(detail: String? = nil)
    case failed(String)

    public var isCompleted: Bool {
        if case .completed = self { return true }
        return false
    }

    public var isBusy: Bool {
        if case .inProgress = self { return true }
        return false
    }
}

/// Pure navigation state for a multi-step setup assistant.
public struct SetupAssistantProgress: Equatable, Sendable {
    public let steps: [SetupStep]
    public var currentIndex: Int

    public init(steps: [SetupStep], currentIndex: Int = 0) {
        self.steps = steps
        self.currentIndex = max(0, min(currentIndex, max(0, steps.count - 1)))
    }

    public var currentStep: SetupStep? {
        steps.indices.contains(currentIndex) ? steps[currentIndex] : nil
    }

    public var canGoBack: Bool { currentIndex > 0 }
    public var isLastStep: Bool { !steps.isEmpty && currentIndex == steps.count - 1 }

    public var fraction: Double {
        guard !steps.isEmpty else { return 0 }
        return Double(currentIndex + 1) / Double(steps.count)
    }

    public func canAdvance(state: SetupStepState) -> Bool {
        guard let step = currentStep else { return false }
        if state.isBusy { return false }
        return state.isCompleted || step.isOptional
    }

    public mutating func goBack() {
        if canGoBack { currentIndex = max(0, currentIndex - 1) }
    }

    public mutating func advance() {
        if currentIndex + 1 < steps.count { currentIndex = min(steps.count - 1, currentIndex + 1) }
    }
}

/// Shared Setup Assistant layout: step rail on the left, active step content on the right,
/// and Back / Skip Setup / Continue / Finish controls at the bottom.
public struct SetupAssistantView<StepContent: View>: View {
    let steps: [SetupStep]
    @Binding var currentIndex: Int
    let accent: Color
    let onAccent: Color
    let stateForStep: (SetupStep) -> SetupStepState
    let onSkip: (() -> Void)?
    let onFinish: () -> Void
    @ViewBuilder let stepContent: (SetupStep) -> StepContent

    public init(
        steps: [SetupStep],
        currentIndex: Binding<Int>,
        accent: Color = .accentColor,
        onAccent: Color = .white,
        stateForStep: @escaping (SetupStep) -> SetupStepState,
        onSkip: (() -> Void)? = nil,
        onFinish: @escaping () -> Void,
        @ViewBuilder stepContent: @escaping (SetupStep) -> StepContent
    ) {
        self.steps = steps
        _currentIndex = currentIndex
        self.accent = accent
        self.onAccent = onAccent
        self.stateForStep = stateForStep
        self.onSkip = onSkip
        self.onFinish = onFinish
        self.stepContent = stepContent
    }

    private var clampedIndex: Int {
        guard !steps.isEmpty else { return 0 }
        return min(max(0, currentIndex), steps.count - 1)
    }

    private var progress: SetupAssistantProgress {
        SetupAssistantProgress(steps: steps, currentIndex: clampedIndex)
    }

    public var body: some View {
        let current = progress.currentStep
        let currentState = current.map(stateForStep) ?? .pending

        VStack(spacing: 0) {
            HStack(spacing: 0) {
                stepRail
                    .frame(width: 220)
                    .background(.quaternary.opacity(0.35))
                Divider()
                VStack(alignment: .leading, spacing: 16) {
                    if let current {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 8) {
                                let stepNum = "\(clampedIndex + 1)"
                                let totalSteps = "\(steps.count)"
                                Text("Step \(stepNum) of \(totalSteps)", bundle: .module)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.secondary)
                                if current.isOptional {
                                    Text("Optional", bundle: .module)
                                        .font(.caption2.weight(.medium))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(.quaternary, in: Capsule())
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Label(current.title, systemImage: current.symbol)
                                .font(.title2.bold())
                            if !current.subtitle.isEmpty {
                                Text(current.subtitle)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }

                        Divider()

                        ScrollView {
                            stepContent(current)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        if case .failed(let message) = currentState, !message.isEmpty {
                            Label(message, systemImage: "exclamationmark.triangle.fill")
                                .foregroundStyle(.red)
                                .font(.callout)
                        }
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }

            Divider()

            HStack(spacing: 12) {
                if clampedIndex == 0, let onSkip {
                    Button {
                        onSkip()
                    } label: {
                        Text("Skip Setup", bundle: .module)
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
                }

                Spacer()

                if progress.canGoBack {
                    Button {
                        currentIndex = max(0, clampedIndex - 1)
                    } label: {
                        Text("Back", bundle: .module)
                    }
                    .disabled(currentState.isBusy)
                }

                Button {
                    if progress.isLastStep {
                        onFinish()
                    } else if !steps.isEmpty {
                        currentIndex = min(steps.count - 1, clampedIndex + 1)
                    }
                } label: {
                    if progress.isLastStep {
                        Text("Finish", bundle: .module)
                    } else {
                        Text("Continue", bundle: .module)
                    }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!progress.canAdvance(state: currentState))
            }
            .padding(16)
        }
        .frame(width: 720, height: 480)
        .noInitialFocus()
    }

    private var stepRail: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                let state = stateForStep(step)
                let isCurrent = index == clampedIndex
                HStack(spacing: 10) {
                    stepBadge(index: index, state: state, isCurrent: isCurrent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(step.title)
                            .font(.callout.weight(isCurrent ? .semibold : .regular))
                            .foregroundStyle(isCurrent ? .primary : .secondary)
                            .lineLimit(1)
                        if case .completed(let detail?) = state, !detail.isEmpty {
                            Text(detail)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(isCurrent ? accent.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 8))
            }
            Spacer()
        }
        .padding(16)
    }

    @ViewBuilder
    private func stepBadge(index: Int, state: SetupStepState, isCurrent: Bool) -> some View {
        switch state {
        case .completed:
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
                .frame(width: 20, height: 20)
        case .inProgress:
            ProgressView()
                .controlSize(.small)
                .frame(width: 20, height: 20)
        case .failed:
            Image(systemName: "exclamationmark.circle.fill")
                .foregroundStyle(.red)
                .frame(width: 20, height: 20)
        case .pending:
            Text("\(index + 1)")
                .font(.caption.monospacedDigit().weight(.semibold))
                .foregroundStyle(isCurrent ? onAccent : .secondary)
                .frame(width: 20, height: 20)
                .background(isCurrent ? accent : Color.secondary.opacity(0.2), in: Circle())
        }
    }
}
