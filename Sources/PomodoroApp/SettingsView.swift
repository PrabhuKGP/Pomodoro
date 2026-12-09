import PomodoroCore
import SwiftUI

struct SettingsView: View {
    @Bindable var engine: PomodoroTimerEngine

    var body: some View {
        Form {
            Section("Presets") {
                HStack(spacing: 10) {
                    ForEach(TimerPreset.allCases) { preset in
                        let isSelected = engine.settings.matchingPreset == preset
                        Button(preset.title) {
                            engine.applyPreset(preset)
                        }
                        .buttonStyle(.bordered)
                        .tint(isSelected ? SessionPhase.focus.accentColor : .secondary)
                    }
                }
            }

            Section("Timer & Break Durations") {
                DurationSettingRow(
                    title: "Focus Duration",
                    value: binding(\.focusMinutes),
                    range: 1...180,
                    unit: "min",
                    accent: SessionPhase.focus.accentColor
                )

                DurationSettingRow(
                    title: "Short Break",
                    value: binding(\.shortBreakMinutes),
                    range: 1...60,
                    unit: "min",
                    accent: SessionPhase.shortBreak.accentColor
                )

                DurationSettingRow(
                    title: "Long Break",
                    value: binding(\.longBreakMinutes),
                    range: 1...90,
                    unit: "min",
                    accent: SessionPhase.longBreak.accentColor
                )

                Stepper(
                    "Sessions Before Long Break: \(engine.settings.sessionsBeforeLongBreak)",
                    value: binding(\.sessionsBeforeLongBreak),
                    in: 1...12
                )
            }

            Section("Daily & Weekly Tracking") {
                HStack {
                    Text("Daily Work Goal")
                    Spacer()
                    Stepper(
                        String(format: "%.1f hours", engine.settings.dailyGoalHours),
                        value: binding(\.dailyGoalHours),
                        in: 0.5...16.0,
                        step: 0.5
                    )
                    .monospacedDigit()
                }

                Picker("Week Starts On", selection: binding(\.weekStartsOnMonday)) {
                    Text("Monday").tag(true)
                    Text("Sunday").tag(false)
                }
                .pickerStyle(.segmented)
            }

            Section("Behavior & Menu Bar") {
                Toggle("Auto-start breaks after focus", isOn: binding(\.autoStartBreak))
                Toggle("Auto-start focus after break", isOn: binding(\.autoStartFocus))
                Toggle("Show countdown timer in menu bar", isOn: binding(\.showTimeInMenuBar))

                HStack {
                    Toggle("Play sound when session completes", isOn: binding(\.playSoundOnComplete))
                    Spacer()
                    Button("Test Sound") {
                        NotificationService.shared.playCompletionSound()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }

            Section {
                HStack {
                    Spacer()
                    Button("Reset Settings to Defaults") {
                        engine.updateSettings(.default)
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .formStyle(.grouped)
        .padding(.horizontal, 8)
    }

    private func binding<T>(_ keyPath: WritableKeyPath<PomodoroSettings, T>) -> Binding<T> {
        Binding(
            get: { engine.settings[keyPath: keyPath] },
            set: { newValue in
                var copy = engine.settings
                copy[keyPath: keyPath] = newValue
                engine.updateSettings(copy)
            }
        )
    }
}

private struct DurationSettingRow: View {
    let title: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    let unit: String
    let accent: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                Spacer()
                Stepper("\(value) \(unit)", value: $value, in: range, step: 1)
                    .monospacedDigit()
            }
            Slider(
                value: Binding(
                    get: { Double(value) },
                    set: { value = Int($0.rounded()) }
                ),
                in: Double(range.lowerBound)...Double(range.upperBound),
                step: 1
            )
            .tint(accent)
        }
        .padding(.vertical, 2)
    }
}
