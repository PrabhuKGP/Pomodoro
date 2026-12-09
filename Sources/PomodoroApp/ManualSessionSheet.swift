import PomodoroCore
import SwiftUI

struct ManualSessionSheet: View {
    @Environment(\.dismiss) private var dismiss
    let engine: PomodoroTimerEngine
    let initialDate: Date

    @State private var startedAt: Date
    @State private var durationMinutes: Int
    @State private var label: String

    init(engine: PomodoroTimerEngine, initialDate: Date = Date()) {
        self.engine = engine
        self.initialDate = initialDate
        _startedAt = State(initialValue: initialDate)
        _durationMinutes = State(initialValue: engine.settings.focusMinutes)
        _label = State(initialValue: engine.currentLabel)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Log Focus Session")
                .font(.title3.bold())

            Form {
                DatePicker("Started At", selection: $startedAt, displayedComponents: [.date, .hourAndMinute])
                Stepper("Duration: \(durationMinutes) min", value: $durationMinutes, in: 1...600, step: 5)
                TextField("Label", text: $label)
                    .textFieldStyle(.roundedBorder)
            }
            .formStyle(.grouped)

            HStack {
                Spacer()
                Button("Cancel") {
                    dismiss()
                }
                Button("Save Session") {
                    engine.addManualSession(
                        startedAt: startedAt,
                        durationMinutes: durationMinutes,
                        label: label
                    )
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 380)
    }
}

struct SessionRowView: View {
    let session: FocusSession
    let onDelete: () -> Void

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.timeStyle = .short
        f.dateStyle = .none
        return f
    }()

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(SessionPhase.focus.accentColor)
                .frame(width: 8, height: 8)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(session.label)
                        .font(.subheadline.weight(.medium))
                    if !session.completedNaturally {
                        Text("Partial")
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(Color.secondary.opacity(0.15)))
                            .foregroundStyle(.secondary)
                    }
                }
                Text("\(Self.timeFormatter.string(from: session.startedAt)) – \(Self.timeFormatter.string(from: session.endedAt))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Text(DurationFormatter.humanDuration(seconds: session.durationSeconds))
                .font(.subheadline.monospacedDigit().weight(.semibold))

            Button(role: .destructive) {
                onDelete()
            } label: {
                Image(systemName: "trash")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("Delete session")
        }
        .padding(.vertical, 4)
    }
}
