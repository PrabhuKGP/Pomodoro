import AppKit
import PomodoroCore
import SwiftUI

struct MenuBarView: View {
    @Bindable var engine: PomodoroTimerEngine
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let today = engine.todaySummary

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(engine.phase.title, systemImage: engine.phase.systemImage)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(engine.phase.accentColor)
                Spacer()
                Text("Cycle \(engine.completedFocusCountInCycle)/\(engine.settings.sessionsBeforeLongBreak)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            HStack(alignment: .center) {
                Text(engine.formattedRemaining)
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Spacer()
                Button {
                    engine.toggleStartPause()
                } label: {
                    Image(systemName: engine.status == .running ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 30))
                        .foregroundStyle(engine.phase.accentColor)
                }
                .buttonStyle(.plain)
            }

            ProgressView(value: engine.progress)
                .tint(engine.phase.accentColor)

            HStack(spacing: 8) {
                Button("Reset") {
                    engine.resetCurrentPhase()
                }
                .disabled(engine.status == .idle && engine.elapsedSeconds < 1)

                if engine.canCompleteAndLogEarly {
                    Button("Finish & Log") {
                        engine.completeAndLogEarly()
                    }
                } else {
                    Button("Skip") {
                        engine.skipToNextPhase()
                    }
                }
            }
            .controlSize(.small)

            Divider()

            HStack {
                Text("Today")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(DurationFormatter.humanDuration(seconds: today.totalSeconds)) / \(String(format: "%.1fh", today.goalHours))")
                    .font(.caption.monospacedDigit().weight(.semibold))
            }

            Divider()

            HStack {
                Button("Open Pomodoro") {
                    openWindow(id: "main")
                    NSApp.activate(ignoringOtherApps: true)
                }
                Spacer()
                Button("Quit") {
                    NSApp.terminate(nil)
                }
            }
            .buttonStyle(.plain)
            .font(.subheadline)
        }
        .padding(14)
        .frame(width: 260)
    }
}
