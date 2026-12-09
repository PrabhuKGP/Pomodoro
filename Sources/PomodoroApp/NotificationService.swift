import AppKit
import Foundation
import PomodoroCore
@preconcurrency import UserNotifications

@MainActor
final class NotificationService {
    static let shared = NotificationService()

    private nonisolated var isRunningInAppBundle: Bool {
        Bundle.main.bundleURL.pathExtension == "app" && Bundle.main.bundleIdentifier != nil
    }

    nonisolated func requestAuthorizationIfAvailable() {
        guard isRunningInAppBundle else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    func playCompletionSound() {
        if let sound = NSSound(named: NSSound.Name("Glass")) ?? NSSound(named: NSSound.Name("Hero")) {
            sound.play()
        } else {
            NSSound.beep()
        }
    }

    func notifyPhaseCompleted(finishedPhase: SessionPhase, loggedSession: FocusSession?, playSound: Bool) {
        if playSound {
            playCompletionSound()
        }

        guard isRunningInAppBundle else { return }

        let content = UNMutableNotificationContent()
        switch finishedPhase {
        case .focus:
            content.title = "Focus Session Complete"
            if let loggedSession {
                let formatted = DurationFormatter.humanDuration(seconds: loggedSession.durationSeconds)
                content.body = "Logged \(formatted) (\(loggedSession.label)). Time for a break!"
            } else {
                content.body = "Great work! Time for a break."
            }
        case .shortBreak:
            content.title = "Short Break Over"
            content.body = "Ready for your next focus session?"
        case .longBreak:
            content.title = "Long Break Over"
            content.body = "Refreshed and ready to start a new cycle!"
        }
        content.sound = playSound ? .default : nil

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }
}
