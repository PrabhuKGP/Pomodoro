import AppKit
import PomodoroCore
import SwiftUI

enum AppTab: String, CaseIterable, Identifiable {
    case timer
    case weekly
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .timer: return "Timer"
        case .weekly: return "Weekly Analysis"
        case .settings: return "Settings"
        }
    }

    var systemImage: String {
        switch self {
        case .timer: return "timer"
        case .weekly: return "chart.bar.xaxis"
        case .settings: return "gearshape"
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}

@main
struct PomodoroApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var engine: PomodoroTimerEngine
    @State private var selectedTab: AppTab = .timer

    init() {
        let timerEngine = PomodoroTimerEngine()
        timerEngine.onPhaseCompleted = { finishedPhase, loggedSession in
            Task { @MainActor in
                NotificationService.shared.notifyPhaseCompleted(
                    finishedPhase: finishedPhase,
                    loggedSession: loggedSession,
                    playSound: timerEngine.settings.playSoundOnComplete
                )
            }
        }
        _engine = State(initialValue: timerEngine)
        Task { @MainActor in
            NotificationService.shared.requestAuthorizationIfAvailable()
        }
    }

    var body: some Scene {
        Window("Pomodoro", id: "main") {
            MainContentView(engine: engine, selectedTab: $selectedTab)
                .frame(minWidth: 780, minHeight: 560)
        }
        .defaultSize(width: 940, height: 640)

        MenuBarExtra {
            MenuBarView(engine: engine)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: engine.phase.systemImage)
                if engine.settings.showTimeInMenuBar {
                    Text(engine.formattedRemaining)
                        .monospacedDigit()
                }
            }
        }
        .menuBarExtraStyle(.window)
    }
}

struct MainContentView: View {
    @Bindable var engine: PomodoroTimerEngine
    @Binding var selectedTab: AppTab

    var body: some View {
        NavigationSplitView {
            List(AppTab.allCases, selection: $selectedTab) { tab in
                Label(tab.title, systemImage: tab.systemImage)
                    .tag(tab)
            }
            .listStyle(.sidebar)
            .safeAreaInset(edge: .bottom) {
                sidebarFooter
            }
            .navigationSplitViewColumnWidth(min: 175, ideal: 195, max: 225)
        } detail: {
            switch selectedTab {
            case .timer:
                TimerView(engine: engine)
            case .weekly:
                WeeklyAnalysisView(engine: engine)
            case .settings:
                SettingsView(engine: engine)
            }
        }
        .navigationTitle(selectedTab.title)
    }

    private var sidebarFooter: some View {
        let today = engine.todaySummary
        return VStack(alignment: .leading, spacing: 6) {
            Divider()
            HStack {
                Text("Today")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(DurationFormatter.humanDuration(seconds: today.totalSeconds))
                    .font(.caption.monospacedDigit().bold())
            }
            ProgressView(value: today.goalProgress)
                .tint(today.metGoal ? .green : SessionPhase.focus.accentColor)
            Text("Goal: \(String(format: "%.1fh", today.goalHours))")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(12)
    }
}
