import PomodoroCore
import SwiftUI

struct TimerView: View {
    @Bindable var engine: PomodoroTimerEngine
    @State private var showingManualSheet = false
    @State private var showingQuickCustomize = false

    private let quickLabels = ["Focus", "Deep Work", "Coding", "Writing", "Study", "Design"]

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                HStack(alignment: .top, spacing: 20) {
                    timerCard
                        .frame(maxWidth: .infinity)

                    todayPanel
                        .frame(width: 310)
                }
            }
            .padding(24)
        }
        .sheet(isPresented: $showingManualSheet) {
            ManualSessionSheet(engine: engine)
        }
    }

    private var timerCard: some View {
        SectionCard {
            VStack(spacing: 22) {
                HStack {
                    Picker("Phase", selection: Binding(
                        get: { engine.phase },
                        set: { engine.selectPhase($0) }
                    )) {
                        ForEach(SessionPhase.allCases, id: \.self) { phase in
                            Text(phase.title).tag(phase)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()

                    Button {
                        showingQuickCustomize.toggle()
                    } label: {
                        Label("Durations", systemImage: "slider.horizontal.3")
                            .font(.subheadline)
                    }
                    .buttonStyle(.bordered)
                    .popover(isPresented: $showingQuickCustomize, arrowEdge: .bottom) {
                        QuickDurationPopover(engine: engine)
                    }
                }

                // Ring & Countdown
                ZStack {
                    Circle()
                        .stroke(engine.phase.accentColor.opacity(0.15), lineWidth: 14)

                    Circle()
                        .trim(from: 0, to: engine.progress)
                        .stroke(
                            engine.phase.accentColor,
                            style: StrokeStyle(lineWidth: 14, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .animation(.easeOut(duration: 0.25), value: engine.progress)

                    VStack(spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: engine.phase.systemImage)
                            Text(engine.phase.title.uppercased())
                                .font(.caption.weight(.bold))
                                .tracking(1.1)
                        }
                        .foregroundStyle(engine.phase.accentColor)

                        Text(engine.formattedRemaining)
                            .font(.system(size: 56, weight: .semibold, design: .rounded))
                            .monospacedDigit()

                        Text(statusLabel)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(width: 240, height: 240)
                .padding(.vertical, 6)

                // Cycle dots toward long break
                VStack(spacing: 6) {
                    HStack(spacing: 8) {
                        ForEach(0..<engine.settings.sessionsBeforeLongBreak, id: \.self) { index in
                            Circle()
                                .fill(index < engine.completedFocusCountInCycle
                                      ? SessionPhase.focus.accentColor
                                      : Color.primary.opacity(0.15))
                                .frame(width: 9, height: 9)
                        }
                    }
                    Text("Cycle \(engine.completedFocusCountInCycle) of \(engine.settings.sessionsBeforeLongBreak) before Long Break")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                // Session Label selector
                if engine.phase == .focus {
                    VStack(spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: "tag")
                                .foregroundStyle(.secondary)
                                .font(.caption)
                            TextField("Session label", text: $engine.currentLabel)
                                .textFieldStyle(.roundedBorder)
                                .frame(maxWidth: 220)
                        }

                        HStack(spacing: 6) {
                            ForEach(quickLabels, id: \.self) { label in
                                Button(label) {
                                    engine.currentLabel = label
                                }
                                .buttonStyle(.plain)
                                .font(.caption)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(
                                    Capsule().fill(
                                        engine.currentLabel == label
                                        ? engine.phase.accentColor.opacity(0.2)
                                        : Color.primary.opacity(0.06)
                                    )
                                )
                                .foregroundStyle(engine.currentLabel == label ? engine.phase.accentColor : .secondary)
                            }
                        }
                    }
                }

                // Controls
                HStack(spacing: 12) {
                    Button {
                        engine.resetCurrentPhase()
                    } label: {
                        Label("Reset", systemImage: "arrow.counterclockwise")
                    }
                    .buttonStyle(.bordered)
                    .disabled(engine.status == .idle && engine.elapsedSeconds < 1)

                    Button {
                        engine.toggleStartPause()
                    } label: {
                        Label(
                            engine.status == .running ? "Pause" : (engine.status == .paused ? "Resume" : "Start"),
                            systemImage: engine.status == .running ? "pause.fill" : "play.fill"
                        )
                        .frame(minWidth: 110)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(engine.phase.accentColor)
                    .controlSize(.large)

                    if engine.canCompleteAndLogEarly {
                        Button {
                            engine.completeAndLogEarly()
                        } label: {
                            Label("Finish & Log", systemImage: "checkmark.circle")
                        }
                        .buttonStyle(.bordered)
                        .help("Save elapsed focus time and move to break")
                    } else {
                        Button {
                            engine.skipToNextPhase()
                        } label: {
                            Label("Skip", systemImage: "forward.end.fill")
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
            .padding(.vertical, 6)
        }
    }

    private var todayPanel: some View {
        let summary = engine.todaySummary

        return SectionCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Today's Work")
                        .font(.headline)
                    Spacer()
                    Button {
                        showingManualSheet = true
                    } label: {
                        Label("Log", systemImage: "plus")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                HStack(alignment: .firstTextBaseline) {
                    Text(DurationFormatter.humanDuration(seconds: summary.totalSeconds))
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Spacer()
                    Text("\(summary.sessionCount) \(summary.sessionCount == 1 ? "session" : "sessions")")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Daily Goal")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(String(format: "%.1f", summary.totalHours))h / \(String(format: "%.1f", summary.goalHours))h")
                            .font(.caption.monospacedDigit().weight(.medium))
                    }

                    ProgressView(value: summary.goalProgress)
                        .tint(summary.metGoal ? .green : SessionPhase.focus.accentColor)
                }

                Divider()

                Text("Completed Today")
                    .font(.subheadline.weight(.semibold))

                if summary.sessions.isEmpty {
                    VStack(spacing: 6) {
                        Image(systemName: "clock.badge.checkmark")
                            .font(.title2)
                            .foregroundStyle(.tertiary)
                        Text("No focus sessions logged today yet.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                } else {
                    VStack(spacing: 6) {
                        ForEach(summary.sessions) { session in
                            SessionRowView(session: session) {
                                engine.deleteSession(id: session.id)
                            }
                            if session.id != summary.sessions.last?.id {
                                Divider()
                            }
                        }
                    }
                }
            }
        }
    }

    private var statusLabel: String {
        switch engine.status {
        case .idle:
            return "Ready · \(Int(engine.totalPhaseSeconds / 60)) min"
        case .running:
            return "In Progress"
        case .paused:
            return "Paused"
        }
    }
}

private struct QuickDurationPopover: View {
    let engine: PomodoroTimerEngine

    @State private var focusMinutes: Int
    @State private var shortBreakMinutes: Int
    @State private var longBreakMinutes: Int

    init(engine: PomodoroTimerEngine) {
        self.engine = engine
        _focusMinutes = State(initialValue: engine.settings.focusMinutes)
        _shortBreakMinutes = State(initialValue: engine.settings.shortBreakMinutes)
        _longBreakMinutes = State(initialValue: engine.settings.longBreakMinutes)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Customize Durations")
                .font(.headline)

            HStack(spacing: 6) {
                ForEach(TimerPreset.allCases) { preset in
                    Button(preset.title) {
                        focusMinutes = preset.focusMinutes
                        shortBreakMinutes = preset.shortBreakMinutes
                        longBreakMinutes = preset.longBreakMinutes
                        applyChanges()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }

            Divider()

            Stepper("Focus: \(focusMinutes) min", value: $focusMinutes, in: 1...180, step: 1)
                .onChange(of: focusMinutes) { _, _ in applyChanges() }

            Stepper("Short Break: \(shortBreakMinutes) min", value: $shortBreakMinutes, in: 1...60, step: 1)
                .onChange(of: shortBreakMinutes) { _, _ in applyChanges() }

            Stepper("Long Break: \(longBreakMinutes) min", value: $longBreakMinutes, in: 1...90, step: 1)
                .onChange(of: longBreakMinutes) { _, _ in applyChanges() }

            if engine.status != .idle {
                Text("Timer is active. New durations apply on Reset or next session.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frame(width: 340)
    }

    private func applyChanges() {
        var updated = engine.settings
        updated.focusMinutes = focusMinutes
        updated.shortBreakMinutes = shortBreakMinutes
        updated.longBreakMinutes = longBreakMinutes
        engine.updateSettings(updated)
    }
}
