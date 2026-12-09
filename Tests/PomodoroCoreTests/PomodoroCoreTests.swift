import Foundation
import Testing
@testable import PomodoroCore

@Suite("PomodoroCore Tests")
struct PomodoroCoreTests {
    private func makeCalendar() -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal
    }

    private func makeDate(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 9, _ minute: Int = 0) -> Date {
        let cal = makeCalendar()
        return cal.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    @Test("Settings clamp invalid bounds and apply presets")
    func settingsClampingAndPresets() {
        let raw = PomodoroSettings(
            focusMinutes: 0,
            shortBreakMinutes: 120,
            longBreakMinutes: -5,
            sessionsBeforeLongBreak: 99,
            dailyGoalHours: 0.1
        )
        let clamped = raw.clamped()
        #expect(clamped.focusMinutes == 1)
        #expect(clamped.shortBreakMinutes == 60)
        #expect(clamped.longBreakMinutes == 1)
        #expect(clamped.sessionsBeforeLongBreak == 12)
        #expect(clamped.dailyGoalHours == 0.5)

        let deep = TimerPreset.deepWork
        #expect(deep.focusMinutes == 50)
        #expect(deep.shortBreakMinutes == 10)
        #expect(deep.longBreakMinutes == 20)
    }

    @MainActor
    @Test("Timer completes focus, logs session, advances cycle to long break")
    func timerCycleAndSessionLogging() {
        var current = makeDate(2026, 12, 9, 10, 0)
        let store = InMemorySessionStore(settings: PomodoroSettings(
            focusMinutes: 25,
            shortBreakMinutes: 5,
            longBreakMinutes: 15,
            sessionsBeforeLongBreak: 2
        ))
        let engine = PomodoroTimerEngine(store: store, calendar: makeCalendar(), now: { current })
        engine.currentLabel = "Coding"

        // Start first focus (25m)
        engine.startOrResume()
        #expect(engine.status == .running)

        // Pause after 10 minutes
        current = current.addingTimeInterval(10 * 60)
        engine.pause()
        #expect(engine.status == .paused)
        #expect(Int(engine.remainingSeconds) == 15 * 60)

        // Resume 30 minutes later and finish remaining 15 minutes
        current = current.addingTimeInterval(30 * 60)
        engine.startOrResume()
        current = current.addingTimeInterval(15 * 60)
        engine.tick()

        // Should have logged exactly 25 minutes (1500s) and transitioned to shortBreak
        #expect(engine.sessions.count == 1)
        #expect(engine.sessions[0].durationSeconds == 1500)
        #expect(engine.sessions[0].label == "Coding")
        #expect(engine.sessions[0].completedNaturally == true)
        #expect(engine.phase == .shortBreak)
        #expect(engine.completedFocusCountInCycle == 1)
        #expect(engine.status == .idle)

        // Skip short break -> focus
        engine.skipToNextPhase()
        #expect(engine.phase == .focus)

        // Complete second focus -> longBreak (since sessionsBeforeLongBreak == 2)
        engine.startOrResume()
        current = current.addingTimeInterval(25 * 60)
        engine.tick()

        #expect(engine.sessions.count == 2)
        #expect(engine.phase == .longBreak)
        #expect(engine.completedFocusCountInCycle == 0)
    }

    @MainActor
    @Test("Early completion logs elapsed active seconds and updates idle settings immediately")
    func earlyCompletionAndSettingsUpdate() {
        var current = makeDate(2026, 12, 9, 14, 0)
        let store = InMemorySessionStore()
        let engine = PomodoroTimerEngine(store: store, calendar: makeCalendar(), now: { current })

        // Updating settings while idle updates countdown immediately
        var updated = engine.settings
        updated.focusMinutes = 40
        updated.shortBreakMinutes = 8
        engine.updateSettings(updated)
        #expect(engine.remainingSeconds == 40 * 60)
        #expect(engine.formattedRemaining == "40:00")

        // Run for 12 minutes then finish early
        engine.startOrResume()
        current = current.addingTimeInterval(12 * 60)
        let logged = engine.completeAndLogEarly()

        #expect(logged != nil)
        #expect(logged?.durationSeconds == TimeInterval(12 * 60))
        #expect(logged?.completedNaturally == false)
        #expect(engine.phase == .shortBreak)
        #expect(engine.remainingSeconds == 8 * 60)
    }

    @Test("Daily summary and weekly analysis compute totals, deltas, streaks, and breakdowns")
    func weeklyAnalysisCalculations() {
        let cal = makeCalendar()
        // Reference date: Wednesday Dec 9, 2026 (Week is Mon Dec 7 - Sun Dec 13)
        let ref = makeDate(2026, 12, 9, 18, 0)
        let settings = PomodoroSettings(dailyGoalHours: 2.0, weekStartsOnMonday: true)

        let sessions: [FocusSession] = [
            // Previous week (Tue Dec 1): 1h
            FocusSession(
                startedAt: makeDate(2026, 12, 1, 10, 0),
                endedAt: makeDate(2026, 12, 1, 11, 0),
                durationSeconds: 3600,
                plannedDurationSeconds: 3600,
                label: "Writing"
            ),
            // Mon Dec 7: 2h (meets 2h goal)
            FocusSession(
                startedAt: makeDate(2026, 12, 7, 9, 0),
                endedAt: makeDate(2026, 12, 7, 11, 0),
                durationSeconds: 7200,
                plannedDurationSeconds: 7200,
                label: "Coding"
            ),
            // Tue Dec 8: 3h (meets 2h goal)
            FocusSession(
                startedAt: makeDate(2026, 12, 8, 14, 0),
                endedAt: makeDate(2026, 12, 8, 17, 0),
                durationSeconds: 10800,
                plannedDurationSeconds: 10800,
                label: "Coding"
            ),
            // Wed Dec 9 (today): 1h (active, below 2h goal)
            FocusSession(
                startedAt: makeDate(2026, 12, 9, 9, 0),
                endedAt: makeDate(2026, 12, 9, 10, 0),
                durationSeconds: 3600,
                plannedDurationSeconds: 3600,
                label: "Study"
            )
        ]

        let analysis = AnalyticsEngine.weeklyAnalysis(
            sessions: sessions,
            referenceDate: ref,
            weekOffset: 0,
            settings: settings,
            baseCalendar: cal
        )

        #expect(analysis.days.count == 7)
        #expect(analysis.totalHours == 6.0)
        #expect(analysis.previousWeekTotalHours == 1.0)
        #expect(analysis.deltaHoursVsPreviousWeek == 5.0)
        #expect(analysis.activeDaysCount == 3)
        #expect(analysis.totalSessions == 3)
        #expect(analysis.mostProductiveDay?.totalHours == 3.0)
        #expect(analysis.currentStreakDays == 3) // Mon, Tue, Wed active
        #expect(analysis.goalStreakDays == 2) // Mon, Tue met 2h goal (today < 2h, falls back to yesterday)
        #expect(analysis.labelBreakdown.first?.label == "Coding")
        #expect(analysis.labelBreakdown.first?.totalHours == 5.0)
        #expect(analysis.hourlyDistribution[9].totalHours == 3.0) // Mon 09:00 (2h) + Wed 09:00 (1h)
    }

    @Test("FileSessionStore persists and reloads sessions and settings")
    func fileStoreRoundTrip() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("PomodoroMacTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = FileSessionStore(directoryURL: tempDir)
        let customSettings = PomodoroSettings(focusMinutes: 45, shortBreakMinutes: 10, longBreakMinutes: 25)
        store.saveSettings(customSettings)

        let session = FocusSession(
            startedAt: makeDate(2026, 12, 9, 11, 0),
            endedAt: makeDate(2026, 12, 9, 11, 45),
            durationSeconds: 2700,
            plannedDurationSeconds: 2700,
            label: "Deep Work"
        )
        store.saveSessions([session])

        let reloadedStore = FileSessionStore(directoryURL: tempDir)
        #expect(reloadedStore.loadSettings() == customSettings)
        #expect(reloadedStore.loadSessions() == [session])
    }
}
