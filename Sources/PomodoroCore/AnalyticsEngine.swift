import Foundation

public struct DailySummary: Identifiable, Equatable, Sendable {
    public var id: Date { date }
    public let date: Date
    public let totalSeconds: TimeInterval
    public let sessionCount: Int
    public let sessions: [FocusSession]
    public let goalHours: Double

    public var totalHours: Double {
        totalSeconds / 3600.0
    }

    public var goalProgress: Double {
        guard goalHours > 0 else { return 0 }
        return min(totalHours / goalHours, 1.0)
    }

    public var metGoal: Bool {
        goalHours > 0 && totalHours >= goalHours
    }
}

public struct LabelBreakdown: Identifiable, Equatable, Sendable {
    public var id: String { label }
    public let label: String
    public let totalSeconds: TimeInterval
    public let sessionCount: Int
    public let percentage: Double

    public var totalHours: Double {
        totalSeconds / 3600.0
    }
}

public struct HourlyBucket: Identifiable, Equatable, Sendable {
    public var id: Int { hour }
    public let hour: Int
    public let totalSeconds: TimeInterval

    public var totalHours: Double {
        totalSeconds / 3600.0
    }
}

public struct WeeklyAnalysis: Equatable, Sendable {
    public let weekStart: Date
    public let weekEnd: Date
    public let days: [DailySummary]
    public let totalSeconds: TimeInterval
    public let previousWeekTotalSeconds: TimeInterval
    public let totalSessions: Int
    public let activeDaysCount: Int
    public let mostProductiveDay: DailySummary?
    public let currentStreakDays: Int
    public let goalStreakDays: Int
    public let labelBreakdown: [LabelBreakdown]
    public let hourlyDistribution: [HourlyBucket]

    public var totalHours: Double {
        totalSeconds / 3600.0
    }

    public var previousWeekTotalHours: Double {
        previousWeekTotalSeconds / 3600.0
    }

    public var deltaHoursVsPreviousWeek: Double {
        totalHours - previousWeekTotalHours
    }

    public var averageDailyHours: Double {
        totalHours / 7.0
    }

    public var averageActiveDayHours: Double {
        guard activeDaysCount > 0 else { return 0 }
        return totalHours / Double(activeDaysCount)
    }
}

public enum AnalyticsEngine {
    public static func configuredCalendar(base: Calendar = .current, weekStartsOnMonday: Bool) -> Calendar {
        var cal = base
        cal.firstWeekday = weekStartsOnMonday ? 2 : 1
        return cal
    }

    public static func startOfWeek(for date: Date, calendar: Calendar) -> Date {
        let components = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return calendar.date(from: components).map { calendar.startOfDay(for: $0) } ?? calendar.startOfDay(for: date)
    }

    public static func dailySummary(
        for date: Date,
        sessions: [FocusSession],
        goalHours: Double,
        calendar: Calendar = .current
    ) -> DailySummary {
        let dayStart = calendar.startOfDay(for: date)
        let matching = sessions
            .filter { calendar.isDate($0.startedAt, inSameDayAs: dayStart) }
            .sorted { $0.startedAt > $1.startedAt }
        let totalSeconds = matching.reduce(0) { $0 + $1.durationSeconds }
        return DailySummary(
            date: dayStart,
            totalSeconds: totalSeconds,
            sessionCount: matching.count,
            sessions: matching,
            goalHours: goalHours
        )
    }

    public static func weeklyAnalysis(
        sessions: [FocusSession],
        referenceDate: Date = Date(),
        weekOffset: Int = 0,
        settings: PomodoroSettings,
        baseCalendar: Calendar = .current
    ) -> WeeklyAnalysis {
        let calendar = configuredCalendar(base: baseCalendar, weekStartsOnMonday: settings.weekStartsOnMonday)
        let currentWeekStart = startOfWeek(for: referenceDate, calendar: calendar)
        let targetWeekStart = calendar.date(byAdding: .weekOfYear, value: weekOffset, to: currentWeekStart) ?? currentWeekStart
        let targetWeekEnd = calendar.date(byAdding: .day, value: 6, to: targetWeekStart) ?? targetWeekStart
        let nextWeekStart = calendar.date(byAdding: .day, value: 7, to: targetWeekStart) ?? targetWeekStart
        let prevWeekStart = calendar.date(byAdding: .weekOfYear, value: -1, to: targetWeekStart) ?? targetWeekStart

        // Group all sessions by startOfDay once for O(n) lookup
        var sessionsByDay: [Date: [FocusSession]] = [:]
        for session in sessions {
            let day = calendar.startOfDay(for: session.startedAt)
            sessionsByDay[day, default: []].append(session)
        }

        var days: [DailySummary] = []
        days.reserveCapacity(7)
        for offset in 0..<7 {
            let dayDate = calendar.date(byAdding: .day, value: offset, to: targetWeekStart) ?? targetWeekStart
            let daySessions = (sessionsByDay[dayDate] ?? []).sorted { $0.startedAt > $1.startedAt }
            let daySeconds = daySessions.reduce(0) { $0 + $1.durationSeconds }
            days.append(
                DailySummary(
                    date: dayDate,
                    totalSeconds: daySeconds,
                    sessionCount: daySessions.count,
                    sessions: daySessions,
                    goalHours: settings.dailyGoalHours
                )
            )
        }

        let weekSessions = sessions.filter { $0.startedAt >= targetWeekStart && $0.startedAt < nextWeekStart }
        let prevWeekSessions = sessions.filter { $0.startedAt >= prevWeekStart && $0.startedAt < targetWeekStart }

        let totalSeconds = weekSessions.reduce(0) { $0 + $1.durationSeconds }
        let prevTotalSeconds = prevWeekSessions.reduce(0) { $0 + $1.durationSeconds }
        let activeDaysCount = days.filter { $0.totalSeconds > 0 }.count
        let mostProductiveDay = days.filter { $0.totalSeconds > 0 }.max { $0.totalSeconds < $1.totalSeconds }

        // Label breakdown for target week
        var labelTotals: [String: (seconds: TimeInterval, count: Int)] = [:]
        for s in weekSessions {
            let entry = labelTotals[s.label] ?? (0, 0)
            labelTotals[s.label] = (entry.seconds + s.durationSeconds, entry.count + 1)
        }
        let breakdown = labelTotals.map { key, val in
            LabelBreakdown(
                label: key,
                totalSeconds: val.seconds,
                sessionCount: val.count,
                percentage: totalSeconds > 0 ? (val.seconds / totalSeconds) * 100.0 : 0
            )
        }.sorted { lhs, rhs in
            if lhs.totalSeconds != rhs.totalSeconds {
                return lhs.totalSeconds > rhs.totalSeconds
            }
            return lhs.label < rhs.label
        }

        // Hourly distribution for target week
        var hourlySeconds = Array(repeating: 0.0, count: 24)
        for s in weekSessions {
            let hour = calendar.component(.hour, from: s.startedAt)
            if (0..<24).contains(hour) {
                hourlySeconds[hour] += s.durationSeconds
            }
        }
        let hourlyDistribution = (0..<24).map { HourlyBucket(hour: $0, totalSeconds: hourlySeconds[$0]) }

        // Streaks evaluated as of referenceDate
        let activeStreak = computeStreak(
            sessionsByDay: sessionsByDay,
            referenceDate: referenceDate,
            calendar: calendar,
            predicate: { daySeconds in daySeconds > 0 }
        )
        let goalThresholdSeconds = settings.dailyGoalHours * 3600.0
        let goalStreak = computeStreak(
            sessionsByDay: sessionsByDay,
            referenceDate: referenceDate,
            calendar: calendar,
            predicate: { daySeconds in goalThresholdSeconds > 0 && daySeconds >= goalThresholdSeconds }
        )

        return WeeklyAnalysis(
            weekStart: targetWeekStart,
            weekEnd: targetWeekEnd,
            days: days,
            totalSeconds: totalSeconds,
            previousWeekTotalSeconds: prevTotalSeconds,
            totalSessions: weekSessions.count,
            activeDaysCount: activeDaysCount,
            mostProductiveDay: mostProductiveDay,
            currentStreakDays: activeStreak,
            goalStreakDays: goalStreak,
            labelBreakdown: breakdown,
            hourlyDistribution: hourlyDistribution
        )
    }

    private static func computeStreak(
        sessionsByDay: [Date: [FocusSession]],
        referenceDate: Date,
        calendar: Calendar,
        predicate: (TimeInterval) -> Bool
    ) -> Int {
        let today = calendar.startOfDay(for: referenceDate)
        func seconds(on day: Date) -> TimeInterval {
            (sessionsByDay[day] ?? []).reduce(0) { $0 + $1.durationSeconds }
        }

        var cursor = today
        if !predicate(seconds(on: cursor)) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today),
                  predicate(seconds(on: yesterday)) else {
                return 0
            }
            cursor = yesterday
        }

        var streak = 0
        while predicate(seconds(on: cursor)) {
            streak += 1
            guard let prev = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = prev
        }
        return streak
    }
}
