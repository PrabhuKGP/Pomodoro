import Foundation
import Observation

@Observable
@MainActor
public final class PomodoroTimerEngine {
    public private(set) var settings: PomodoroSettings
    public private(set) var phase: SessionPhase = .focus
    public private(set) var status: TimerStatus = .idle
    public private(set) var remainingSeconds: TimeInterval
    public private(set) var totalPhaseSeconds: TimeInterval
    public private(set) var completedFocusCountInCycle: Int = 0
    public private(set) var sessions: [FocusSession]
    public var currentLabel: String = "Focus"

    @ObservationIgnored
    private let store: SessionStoring

    @ObservationIgnored
    private let now: () -> Date

    @ObservationIgnored
    private let calendar: Calendar

    @ObservationIgnored
    private var timer: Timer?

    @ObservationIgnored
    private var targetEndDate: Date?

    @ObservationIgnored
    private var activeSessionStartedAt: Date?

    @ObservationIgnored
    public var onPhaseCompleted: ((SessionPhase, FocusSession?) -> Void)?

    public init(
        store: SessionStoring = FileSessionStore(),
        calendar: Calendar = .current,
        now: @escaping () -> Date = Date.init
    ) {
        self.store = store
        self.calendar = calendar
        self.now = now
        let loadedSettings = store.loadSettings().clamped()
        self.settings = loadedSettings
        self.sessions = store.loadSessions()
        let initialDuration = loadedSettings.duration(for: .focus)
        self.totalPhaseSeconds = initialDuration
        self.remainingSeconds = initialDuration
    }

    public var elapsedSeconds: TimeInterval {
        max(0, totalPhaseSeconds - remainingSeconds)
    }

    public var progress: Double {
        guard totalPhaseSeconds > 0 else { return 0 }
        return min(max(elapsedSeconds / totalPhaseSeconds, 0), 1)
    }

    public var formattedRemaining: String {
        DurationFormatter.countdownString(seconds: remainingSeconds)
    }

    public var canCompleteAndLogEarly: Bool {
        phase == .focus && status != .idle && elapsedSeconds >= 1
    }

    public var todaySummary: DailySummary {
        AnalyticsEngine.dailySummary(
            for: now(),
            sessions: sessions,
            goalHours: settings.dailyGoalHours,
            calendar: calendar
        )
    }

    public func weeklyAnalysis(weekOffset: Int = 0) -> WeeklyAnalysis {
        AnalyticsEngine.weeklyAnalysis(
            sessions: sessions,
            referenceDate: now(),
            weekOffset: weekOffset,
            settings: settings,
            baseCalendar: calendar
        )
    }

    public func startOrResume() {
        guard status != .running else { return }
        let current = now()
        if status == .idle {
            totalPhaseSeconds = settings.duration(for: phase)
            remainingSeconds = totalPhaseSeconds
            activeSessionStartedAt = current
        } else if activeSessionStartedAt == nil {
            activeSessionStartedAt = current
        }
        targetEndDate = current.addingTimeInterval(remainingSeconds)
        status = .running
        startTimerLoop()
    }

    public func pause() {
        guard status == .running else { return }
        let current = now()
        if let targetEndDate {
            remainingSeconds = max(0, targetEndDate.timeIntervalSince(current))
        }
        targetEndDate = nil
        status = .paused
        stopTimerLoop()
    }

    public func toggleStartPause() {
        switch status {
        case .idle, .paused:
            startOrResume()
        case .running:
            pause()
        }
    }

    public func resetCurrentPhase() {
        stopTimerLoop()
        targetEndDate = nil
        activeSessionStartedAt = nil
        status = .idle
        totalPhaseSeconds = settings.duration(for: phase)
        remainingSeconds = totalPhaseSeconds
    }

    public func selectPhase(_ newPhase: SessionPhase) {
        stopTimerLoop()
        targetEndDate = nil
        activeSessionStartedAt = nil
        phase = newPhase
        status = .idle
        totalPhaseSeconds = settings.duration(for: newPhase)
        remainingSeconds = totalPhaseSeconds
    }

    public func skipToNextPhase() {
        stopTimerLoop()
        targetEndDate = nil
        activeSessionStartedAt = nil
        let next = nextPhaseAfter(phase, incrementCycle: false)
        phase = next
        status = .idle
        totalPhaseSeconds = settings.duration(for: next)
        remainingSeconds = totalPhaseSeconds
    }

    @discardableResult
    public func completeAndLogEarly() -> FocusSession? {
        guard phase == .focus else {
            skipToNextPhase()
            return nil
        }

        let current = now()
        if status == .running, let targetEndDate {
            remainingSeconds = max(0, targetEndDate.timeIntervalSince(current))
        }
        let worked = elapsedSeconds
        guard worked >= 1 else {
            resetCurrentPhase()
            return nil
        }

        let logged = FocusSession(
            startedAt: activeSessionStartedAt ?? current.addingTimeInterval(-worked),
            endedAt: current,
            durationSeconds: worked,
            plannedDurationSeconds: totalPhaseSeconds,
            label: currentLabel,
            completedNaturally: false
        )
        appendSession(logged)

        stopTimerLoop()
        targetEndDate = nil
        activeSessionStartedAt = nil
        let next = nextPhaseAfter(.focus, incrementCycle: true)
        phase = next
        status = .idle
        totalPhaseSeconds = settings.duration(for: next)
        remainingSeconds = totalPhaseSeconds
        return logged
    }

    public func updateSettings(_ newSettings: PomodoroSettings) {
        let clamped = newSettings.clamped()
        settings = clamped
        store.saveSettings(clamped)
        if status == .idle {
            totalPhaseSeconds = clamped.duration(for: phase)
            remainingSeconds = totalPhaseSeconds
        }
    }

    public func applyPreset(_ preset: TimerPreset) {
        var updated = settings
        updated.focusMinutes = preset.focusMinutes
        updated.shortBreakMinutes = preset.shortBreakMinutes
        updated.longBreakMinutes = preset.longBreakMinutes
        updateSettings(updated)
    }

    @discardableResult
    public func addManualSession(startedAt: Date, durationMinutes: Int, label: String) -> FocusSession {
        let clampedMinutes = min(max(durationMinutes, 1), 600)
        let seconds = TimeInterval(clampedMinutes * 60)
        let session = FocusSession(
            startedAt: startedAt,
            endedAt: startedAt.addingTimeInterval(seconds),
            durationSeconds: seconds,
            plannedDurationSeconds: seconds,
            label: label,
            completedNaturally: true
        )
        appendSession(session)
        return session
    }

    public func deleteSession(id: UUID) {
        sessions.removeAll { $0.id == id }
        store.saveSessions(sessions)
    }

    public func tick(at currentDate: Date? = nil) {
        guard status == .running, let targetEndDate else { return }
        let current = currentDate ?? now()
        let remaining = targetEndDate.timeIntervalSince(current)
        if remaining <= 0 {
            remainingSeconds = 0
            handlePhaseFinished(at: current)
        } else {
            remainingSeconds = remaining
        }
    }

    private func handlePhaseFinished(at currentDate: Date) {
        stopTimerLoop()
        let finishedPhase = phase
        var loggedSession: FocusSession?

        if finishedPhase == .focus {
            let started = activeSessionStartedAt ?? currentDate.addingTimeInterval(-totalPhaseSeconds)
            let session = FocusSession(
                startedAt: started,
                endedAt: currentDate,
                durationSeconds: totalPhaseSeconds,
                plannedDurationSeconds: totalPhaseSeconds,
                label: currentLabel,
                completedNaturally: true
            )
            appendSession(session)
            loggedSession = session
        }

        targetEndDate = nil
        activeSessionStartedAt = nil

        let next = nextPhaseAfter(finishedPhase, incrementCycle: finishedPhase == .focus)
        phase = next
        totalPhaseSeconds = settings.duration(for: next)
        remainingSeconds = totalPhaseSeconds
        status = .idle

        onPhaseCompleted?(finishedPhase, loggedSession)

        let shouldAutoStart = next.isWorkPhase ? settings.autoStartFocus : settings.autoStartBreak
        if shouldAutoStart {
            startOrResume()
        }
    }

    private func nextPhaseAfter(_ currentPhase: SessionPhase, incrementCycle: Bool) -> SessionPhase {
        switch currentPhase {
        case .focus:
            if incrementCycle {
                completedFocusCountInCycle += 1
            }
            if completedFocusCountInCycle >= settings.sessionsBeforeLongBreak {
                completedFocusCountInCycle = 0
                return .longBreak
            }
            return .shortBreak
        case .shortBreak, .longBreak:
            return .focus
        }
    }

    private func appendSession(_ session: FocusSession) {
        sessions.insert(session, at: 0)
        sessions.sort { $0.startedAt > $1.startedAt }
        store.saveSessions(sessions)
    }

    private func startTimerLoop() {
        stopTimerLoop()
        let scheduled = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.tick()
            }
        }
        RunLoop.main.add(scheduled, forMode: .common)
        timer = scheduled
    }

    private func stopTimerLoop() {
        timer?.invalidate()
        timer = nil
    }
}
