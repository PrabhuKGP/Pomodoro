import Charts
import PomodoroCore
import SwiftUI

struct WeeklyAnalysisView: View {
    @Bindable var engine: PomodoroTimerEngine
    @State private var weekOffset: Int = 0
    @State private var selectedDayDate: Date?
    @State private var manualSheetDate: Date?

    private static let dayShortFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEE"
        return f
    }()

    private static let dayFullFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .none
        return f
    }()

    private static let rangeFormatter: DateIntervalFormatter = {
        let f = DateIntervalFormatter()
        f.dateStyle = .medium
        f.timeStyle = .none
        return f
    }()

    var body: some View {
        let analysis = engine.weeklyAnalysis(weekOffset: weekOffset)
        let activeSelectedDay = resolvedSelectedDay(in: analysis)

        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                headerBar(analysis: analysis)

                kpiGrid(analysis: analysis)

                dailyChartCard(analysis: analysis, selectedDay: activeSelectedDay)

                HStack(alignment: .top, spacing: 20) {
                    hourlyChartCard(analysis: analysis)
                        .frame(maxWidth: .infinity)

                    labelBreakdownCard(analysis: analysis)
                        .frame(width: 300)
                }

                if let day = activeSelectedDay {
                    selectedDayCard(day: day)
                }
            }
            .padding(24)
        }
        .sheet(item: Binding(
            get: { manualSheetDate.map { IdentifiableDate(date: $0) } },
            set: { manualSheetDate = $0?.date }
        )) { wrapper in
            ManualSessionSheet(engine: engine, initialDate: wrapper.date)
        }
    }

    private func headerBar(analysis: WeeklyAnalysis) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Weekly Analysis")
                    .font(.title2.bold())
                Text(Self.rangeFormatter.string(from: analysis.weekStart, to: analysis.weekEnd))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            HStack(spacing: 8) {
                Button {
                    weekOffset -= 1
                    selectedDayDate = nil
                } label: {
                    Image(systemName: "chevron.left")
                }
                .buttonStyle(.bordered)
                .help("Previous Week")

                Button("This Week") {
                    weekOffset = 0
                    selectedDayDate = nil
                }
                .buttonStyle(.bordered)
                .disabled(weekOffset == 0)

                Button {
                    weekOffset += 1
                    selectedDayDate = nil
                } label: {
                    Image(systemName: "chevron.right")
                }
                .buttonStyle(.bordered)
                .disabled(weekOffset >= 0)
                .help("Next Week")
            }
        }
    }

    private func kpiGrid(analysis: WeeklyAnalysis) -> some View {
        let delta = analysis.deltaHoursVsPreviousWeek
        let deltaPrefix = delta >= 0 ? "+" : ""
        let deltaSubtitle = String(format: "%@%.1fh vs prev week", deltaPrefix, delta)

        return LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: 14),
                GridItem(.flexible(), spacing: 14),
                GridItem(.flexible(), spacing: 14),
                GridItem(.flexible(), spacing: 14)
            ],
            spacing: 14
        ) {
            KpiCard(
                title: "Total Work",
                value: DurationFormatter.humanDuration(seconds: analysis.totalSeconds),
                subtitle: deltaSubtitle,
                subtitleColor: delta >= 0 ? .green : .orange,
                systemImage: "clock.fill",
                accent: SessionPhase.focus.accentColor
            )

            KpiCard(
                title: "Daily Average",
                value: DurationFormatter.decimalHours(analysis.averageDailyHours),
                subtitle: "\(analysis.activeDaysCount)/7 active days",
                subtitleColor: .secondary,
                systemImage: "chart.bar.fill",
                accent: .blue
            )

            KpiCard(
                title: "Most Productive",
                value: analysis.mostProductiveDay.map { Self.dayShortFormatter.string(from: $0.date) } ?? "—",
                subtitle: analysis.mostProductiveDay.map {
                    DurationFormatter.humanDuration(seconds: $0.totalSeconds)
                } ?? "No sessions",
                subtitleColor: .secondary,
                systemImage: "trophy.fill",
                accent: .orange
            )

            KpiCard(
                title: "Sessions & Streak",
                value: "\(analysis.totalSessions)",
                subtitle: "\(analysis.currentStreakDays)d streak · \(analysis.goalStreakDays)d goal",
                subtitleColor: .secondary,
                systemImage: "flame.fill",
                accent: .purple
            )
        }
    }

    private func dailyChartCard(analysis: WeeklyAnalysis, selectedDay: DailySummary?) -> some View {
        let maxDayHours = max(
            analysis.days.map(\.totalHours).max() ?? 0,
            engine.settings.dailyGoalHours
        )
        let yUpper = max(1.0, ceil(maxDayHours * 1.15))

        return SectionCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Daily Hours Worked")
                        .font(.headline)
                    Spacer()
                    HStack(spacing: 14) {
                        LegendDot(color: SessionPhase.focus.accentColor, label: "Work")
                        LegendDot(color: .green, label: "Goal Met")
                    }
                    .font(.caption)
                }

                Chart {
                    ForEach(analysis.days) { day in
                        let isSelected = selectedDay?.date == day.date
                        BarMark(
                            x: .value("Day", day.date, unit: .day),
                            y: .value("Hours", day.totalHours)
                        )
                        .foregroundStyle(barColor(for: day, isSelected: isSelected))
                        .cornerRadius(6)
                        .annotation(position: .top, spacing: 4) {
                            if day.totalHours > 0 {
                                Text(String(format: "%.1fh", day.totalHours))
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(isSelected ? .primary : .secondary)
                            }
                        }
                    }

                    RuleMark(y: .value("Daily Goal", engine.settings.dailyGoalHours))
                        .foregroundStyle(Color.secondary.opacity(0.6))
                        .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                        .annotation(position: .top, alignment: .leading) {
                            Text("Goal \(String(format: "%.1fh", engine.settings.dailyGoalHours))")
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(.secondary)
                        }
                }
                .chartYScale(domain: 0...yUpper)
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day)) { value in
                        AxisValueLabel(format: .dateTime.weekday(.abbreviated))
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading) { value in
                        AxisGridLine()
                        AxisValueLabel {
                            if let hours = value.as(Double.self) {
                                Text("\(String(format: "%.0fh", hours))")
                            }
                        }
                    }
                }
                .frame(height: 220)

                // Day selector bar for reliable click inspection on macOS
                HStack(spacing: 8) {
                    ForEach(analysis.days) { day in
                        let isSelected = selectedDay?.date == day.date
                        Button {
                            selectedDayDate = day.date
                        } label: {
                            VStack(spacing: 2) {
                                Text(Self.dayShortFormatter.string(from: day.date))
                                    .font(.caption.weight(.semibold))
                                Text(DurationFormatter.decimalHours(day.totalHours))
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(isSelected ? SessionPhase.focus.accentColor.opacity(0.16) : Color.primary.opacity(0.04))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(isSelected ? SessionPhase.focus.accentColor : Color.clear, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func hourlyChartCard(analysis: WeeklyAnalysis) -> some View {
        SectionCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Peak Focus Hours")
                    .font(.headline)

                if analysis.totalSessions == 0 {
                    Text("Complete focus sessions this week to see your peak hours.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 150, alignment: .center)
                } else {
                    Chart(analysis.hourlyDistribution) { bucket in
                        BarMark(
                            x: .value("Hour", bucket.hour),
                            y: .value("Hours", bucket.totalHours)
                        )
                        .foregroundStyle(Color.accentColor.gradient)
                        .cornerRadius(3)
                    }
                    .chartXScale(domain: 0...23)
                    .chartXAxis {
                        AxisMarks(values: [0, 6, 12, 18, 23]) { value in
                            AxisGridLine()
                            AxisValueLabel {
                                if let h = value.as(Int.self) {
                                    Text(String(format: "%02d:00", h))
                                }
                            }
                        }
                    }
                    .frame(height: 160)
                }
            }
        }
    }

    private func labelBreakdownCard(analysis: WeeklyAnalysis) -> some View {
        SectionCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Work by Label")
                    .font(.headline)

                if analysis.labelBreakdown.isEmpty {
                    Text("No sessions logged this week.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 150, alignment: .center)
                } else {
                    VStack(spacing: 10) {
                        ForEach(analysis.labelBreakdown) { item in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(item.label)
                                        .font(.subheadline.weight(.medium))
                                    Spacer()
                                    Text("\(DurationFormatter.humanDuration(seconds: item.totalSeconds)) (\(Int(item.percentage.rounded()))%)")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                                ProgressView(value: item.percentage / 100.0)
                                    .tint(SessionPhase.focus.accentColor)
                            }
                        }
                    }
                }
            }
        }
    }

    private func selectedDayCard(day: DailySummary) -> some View {
        SectionCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Self.dayFullFormatter.string(from: day.date))
                            .font(.headline)
                        Text("\(DurationFormatter.humanDuration(seconds: day.totalSeconds)) across \(day.sessionCount) \(day.sessionCount == 1 ? "session" : "sessions")")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Button {
                        manualSheetDate = day.date.addingTimeInterval(10 * 3600)
                    } label: {
                        Label("Add Session", systemImage: "plus")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                if day.sessions.isEmpty {
                    Text("No focus sessions recorded on this day.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 8)
                } else {
                    Divider()
                    ForEach(day.sessions) { session in
                        SessionRowView(session: session) {
                            engine.deleteSession(id: session.id)
                        }
                        if session.id != day.sessions.last?.id {
                            Divider()
                        }
                    }
                }
            }
        }
    }

    private func resolvedSelectedDay(in analysis: WeeklyAnalysis) -> DailySummary? {
        if let selectedDayDate,
           let matched = analysis.days.first(where: { Calendar.current.isDate($0.date, inSameDayAs: selectedDayDate) }) {
            return matched
        }
        if weekOffset == 0,
           let today = analysis.days.first(where: { Calendar.current.isDateInToday($0.date) }) {
            return today
        }
        return analysis.mostProductiveDay ?? analysis.days.first
    }

    private func barColor(for day: DailySummary, isSelected: Bool) -> Color {
        let base: Color = day.metGoal ? .green : SessionPhase.focus.accentColor
        return isSelected ? base : base.opacity(0.75)
    }
}

private struct IdentifiableDate: Identifiable {
    let id = UUID()
    let date: Date
}

private struct KpiCard: View {
    let title: String
    let value: String
    let subtitle: String
    let subtitleColor: Color
    let systemImage: String
    let accent: Color

    var body: some View {
        SectionCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(title)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Image(systemName: systemImage)
                        .font(.caption)
                        .foregroundStyle(accent)
                }

                Text(value)
                    .font(.title2.bold().monospacedDigit())
                    .lineLimit(1)

                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(subtitleColor)
                    .lineLimit(1)
            }
        }
    }
}

private struct LegendDot: View {
    let color: Color
    let label: String

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text(label)
                .foregroundStyle(.secondary)
        }
    }
}
