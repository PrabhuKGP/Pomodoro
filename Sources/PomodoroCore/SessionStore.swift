import Foundation

public protocol SessionStoring: Sendable {
    func loadSessions() -> [FocusSession]
    func saveSessions(_ sessions: [FocusSession])
    func loadSettings() -> PomodoroSettings
    func saveSettings(_ settings: PomodoroSettings)
}

public final class FileSessionStore: SessionStoring, @unchecked Sendable {
    public let directoryURL: URL
    private let sessionsURL: URL
    private let settingsURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder
    private let lock = NSLock()

    public init(directoryURL: URL? = nil) {
        let baseDir: URL
        if let directoryURL {
            baseDir = directoryURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
            baseDir = appSupport.appendingPathComponent("PomodoroMac", isDirectory: true)
        }
        self.directoryURL = baseDir
        self.sessionsURL = baseDir.appendingPathComponent("sessions.json")
        self.settingsURL = baseDir.appendingPathComponent("settings.json")

        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec
    }

    private func ensureDirectoryExists() {
        try? FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
    }

    public func loadSessions() -> [FocusSession] {
        lock.lock()
        defer { lock.unlock() }
        guard let data = try? Data(contentsOf: sessionsURL),
              let sessions = try? decoder.decode([FocusSession].self, from: data) else {
            return []
        }
        return sessions.sorted { $0.startedAt > $1.startedAt }
    }

    public func saveSessions(_ sessions: [FocusSession]) {
        lock.lock()
        defer { lock.unlock() }
        ensureDirectoryExists()
        let sorted = sessions.sorted { $0.startedAt > $1.startedAt }
        if let data = try? encoder.encode(sorted) {
            try? data.write(to: sessionsURL, options: .atomic)
        }
    }

    public func loadSettings() -> PomodoroSettings {
        lock.lock()
        defer { lock.unlock() }
        guard let data = try? Data(contentsOf: settingsURL),
              let settings = try? decoder.decode(PomodoroSettings.self, from: data) else {
            return .default
        }
        return settings.clamped()
    }

    public func saveSettings(_ settings: PomodoroSettings) {
        lock.lock()
        defer { lock.unlock() }
        ensureDirectoryExists()
        if let data = try? encoder.encode(settings.clamped()) {
            try? data.write(to: settingsURL, options: .atomic)
        }
    }
}

public final class InMemorySessionStore: SessionStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var sessions: [FocusSession]
    private var settings: PomodoroSettings

    public init(sessions: [FocusSession] = [], settings: PomodoroSettings = .default) {
        self.sessions = sessions
        self.settings = settings.clamped()
    }

    public func loadSessions() -> [FocusSession] {
        lock.lock()
        defer { lock.unlock() }
        return sessions.sorted { $0.startedAt > $1.startedAt }
    }

    public func saveSessions(_ sessions: [FocusSession]) {
        lock.lock()
        defer { lock.unlock() }
        self.sessions = sessions.sorted { $0.startedAt > $1.startedAt }
    }

    public func loadSettings() -> PomodoroSettings {
        lock.lock()
        defer { lock.unlock() }
        return settings
    }

    public func saveSettings(_ settings: PomodoroSettings) {
        lock.lock()
        defer { lock.unlock() }
        self.settings = settings.clamped()
    }
}
