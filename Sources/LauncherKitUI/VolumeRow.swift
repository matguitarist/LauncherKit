import AppShellKit
import SwiftUI

/// A volume setting as every launcher shows it: the title, a slider between a quiet and a loud speaker, and the value
/// as a percent beside it. The value is a whole number (0 to 100 by default) that moves in `step`s, so a game that
/// changes the volume in fives with its own keys shows the same values here. The launcher reads and writes its
/// game's file; this row only shows the number.
public struct VolumeRow: View {
    private let title: Text
    @Binding private var value: Int
    private let range: ClosedRange<Int>
    private let step: Int

    /// A row titled Volume.
    public init(value: Binding<Int>, in range: ClosedRange<Int> = 0...100, step: Int = 5) {
        self.init(Text("Volume", bundle: .module), value: value, in: range, step: step)
    }

    /// A row with the launcher's own title, such as Music or Sound Effects.
    public init(_ title: Text, value: Binding<Int>, in range: ClosedRange<Int> = 0...100, step: Int = 5) {
        self.title = title
        _value = value
        self.range = range
        self.step = max(step, 1)
    }

    public var body: some View {
        LabeledContent {
            HStack(spacing: 8) {
                // No step on the Slider: its tick marks would crowd the row; the binding snaps instead.
                Slider(value: slider, in: Double(range.lowerBound)...Double(range.upperBound)) {
                    title
                } minimumValueLabel: {
                    Image(systemName: "speaker.fill").foregroundStyle(.secondary).accessibilityHidden(true)
                } maximumValueLabel: {
                    Image(systemName: "speaker.wave.3.fill").foregroundStyle(.secondary).accessibilityHidden(true)
                }
                .labelsHidden()
                .accessibilityValue(Text(percent(value)))
                // The widest value holds the place, so the slider keeps its length as the number changes.
                ZStack(alignment: .trailing) {
                    Text(percent(range.upperBound)).hidden()
                    Text(percent(value))
                }
                .monospacedDigit()
                .accessibilityHidden(true)
            }
        } label: {
            title
        }
    }

    private var slider: Binding<Double> {
        Binding { Double(value) } set: { value = Self.snap($0, in: range, step: step) }
    }

    private func percent(_ value: Int) -> String {
        Self.percent(value, of: range)
    }

    /// The slider's position as a value the game can have: the nearest step, inside the range.
    static func snap(_ position: Double, in range: ClosedRange<Int>, step: Int) -> Int {
        let steps = ((position - Double(range.lowerBound)) / Double(step)).rounded()
        return min(max(range.lowerBound + Int(steps) * step, range.lowerBound), range.upperBound)
    }

    /// "50 %" in French, "50%" in English, as a share of the range's top.
    static func percent(_ value: Int, of range: ClosedRange<Int>) -> String {
        (Double(value) / Double(max(range.upperBound, 1))).formatted(.percent.precision(.fractionLength(0)).locale(.app))
    }
}
