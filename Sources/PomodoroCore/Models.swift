import Foundation

public enum SessionPhase: String, Codable, CaseIterable, Sendable {
    case focus
    case shortBreak
    case longBreak

    public var title: String {
        switch self {
        case .focus:
            return "Focus"
        case .shortBreak:
            return "Short Break"
        case .longBreak:
            return "Long Break"
        }
    }

    public var systemImage: String {
        switch self {
        case .focus:
            return "flame.fill"
        case .shortBreak:
            return "cup.and.saucer.fill"
        case .longBreak:
            return "leaf.fill"
        }
    }

    public var isWorkPhase: Bool {
        self == .focus
    }
}

public enum TimerStatus: String, Codable, Sendable {
    case idle
    case running
    case paused
}

public enum TimerPreset: String, CaseIterable, Identifiable, Sendable {
    case classic
    case deepWork
    case sprint

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .classic: return "Classic (25/5/15)"
        case .deepWork: return "Deep Work (50/10/20)"
        case .sprint: return "Sprint (15/3/10)"
        }
    }

    public var focusMinutes: Int {
        switch self {
        case .classic: return 25
        case .deepWork: return 50
        case .sprint: return 15
        }
    }

    public var shortBreakMinutes: Int {
        switch self {
        case .classic: return 5
        case .deepWork: return 10
        case .sprint: return 3
        }
    }

    public var longBreakMinutes: Int {
        switch self {
        case .classic: return 15
        case .deepWork: return 20
        case .sprint: return 10
        }
    }
}

public struct PomodoroSettings: Codable, Equatable, Sendable {
    public var focusMinutes: Int
    public var shortBreakMinutes: Int
    public var longBreakMinutes: Int
    public var sessionsBeforeLongBreak: Int
    public var dailyGoalHours: Double
    public var autoStartBreak: Bool
    public var autoStartFocus: Bool
    public var playSoundOnComplete: Bool
    public var showTimeInMenuBar: Bool
    public var weekStartsOnMonday: Bool

    public static let `default` = PomodoroSettings(
        focusMinutes: 25,
        shortBreakMinutes: 5,
        longBreakMinutes: 15,
        sessionsBeforeLongBreak: 4,
        dailyGoalHours: 4.0,
        autoStartBreak: false,
        autoStartFocus: false,
        playSoundOnComplete: true,
        showTimeInMenuBar: true,
        weekStartsOnMonday: true
    )

    public init(
        focusMinutes: Int = 25,
        shortBreakMinutes: Int = 5,
        longBreakMinutes: Int = 15,
        sessionsBeforeLongBreak: Int = 4,
        dailyGoalHours: Double = 4.0,
        autoStartBreak: Bool = false,
        autoStartFocus: Bool = false,
        playSoundOnComplete: Bool = true,
        showTimeInMenuBar: Bool = true,
        weekStartsOnMonday: Bool = true
    ) {
        self.focusMinutes = focusMinutes
        self.shortBreakMinutes = shortBreakMinutes
        self.longBreakMinutes = longBreakMinutes
        self.sessionsBeforeLongBreak = sessionsBeforeLongBreak
        self.dailyGoalHours = dailyGoalHours
        self.autoStartBreak = autoStartBreak
        self.autoStartFocus = autoStartFocus
        self.playSoundOnComplete = playSoundOnComplete
        self.showTimeInMenuBar = showTimeInMenuBar
        self.weekStartsOnMonday = weekStartsOnMonday
    }

    public func clamped() -> PomodoroSettings {
        PomodoroSettings(
            focusMinutes: min(max(focusMinutes, 1), 180),
            shortBreakMinutes: min(max(shortBreakMinutes, 1), 60),
            longBreakMinutes: min(max(longBreakMinutes, 1), 90),
            sessionsBeforeLongBreak: min(max(sessionsBeforeLongBreak, 1), 12),
            dailyGoalHours: min(max(dailyGoalHours, 0.5), 16.0),
            autoStartBreak: autoStartBreak,
            autoStartFocus: autoStartFocus,
            playSoundOnComplete: playSoundOnComplete,
            showTimeInMenuBar: showTimeInMenuBar,
            weekStartsOnMonday: weekStartsOnMonday
        )
    }

    public func duration(for phase: SessionPhase) -> TimeInterval {
        let clampedSettings = clamped()
        switch phase {
        case .focus:
            return TimeInterval(clampedSettings.focusMinutes * 60)
        case .shortBreak:
            return TimeInterval(clampedSettings.shortBreakMinutes * 60)
        case .longBreak:
            return TimeInterval(clampedSettings.longBreakMinutes * 60)
        }
    }

    public var matchingPreset: TimerPreset? {
        TimerPreset.allCases.first {
            $0.focusMinutes == focusMinutes &&
            $0.shortBreakMinutes == shortBreakMinutes &&
            $0.longBreakMinutes == longBreakMinutes
        }
    }
}

public struct FocusSession: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public let startedAt: Date
    public let endedAt: Date
    public let durationSeconds: TimeInterval
    public let plannedDurationSeconds: TimeInterval
    public let label: String
    public let completedNaturally: Bool

    public init(
        id: UUID = UUID(),
        startedAt: Date,
        endedAt: Date,
        durationSeconds: TimeInterval,
        plannedDurationSeconds: TimeInterval,
        label: String = "Focus",
        completedNaturally: Bool = true
    ) {
        self.id = id
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.durationSeconds = max(0, durationSeconds)
        self.plannedDurationSeconds = max(0, plannedDurationSeconds)
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        self.label = trimmed.isEmpty ? "Focus" : trimmed
        self.completedNaturally = completedNaturally
    }

    public var durationHours: Double {
        durationSeconds / 3600.0
    }

    public var durationMinutes: Double {
        durationSeconds / 60.0
    }
}

public enum DurationFormatter {
    public static func countdownString(seconds: TimeInterval) -> String {
        let clamped = max(0, Int(ceil(seconds)))
        let hours = clamped / 3600
        let minutes = (clamped % 3600) / 60
        let secs = clamped % 60
        if clamped >= 6000 { // >= 100 minutes: show H:MM:SS
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        let totalMinutes = clamped / 60
        return String(format: "%02d:%02d", totalMinutes, secs)
    }

    public static func humanDuration(seconds: TimeInterval) -> String {
        let totalMinutes = Int((seconds / 60.0).rounded())
        let hours = totalMinutes / 60
        let mins = totalMinutes % 60
        if hours > 0 && mins > 0 {
            return "\(hours)h \(mins)m"
        } else if hours > 0 {
            return "\(hours)h"
        } else {
            return "\(mins)m"
        }
    }

    public static func decimalHours(_ hours: Double) -> String {
        String(format: "%.1fh", hours)
    }
}
