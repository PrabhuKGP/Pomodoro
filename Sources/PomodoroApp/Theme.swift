import PomodoroCore
import SwiftUI

extension SessionPhase {
    var accentColor: Color {
        switch self {
        case .focus:
            return Color(red: 0.92, green: 0.34, blue: 0.28)
        case .shortBreak:
            return Color(red: 0.16, green: 0.67, blue: 0.56)
        case .longBreak:
            return Color(red: 0.24, green: 0.51, blue: 0.88)
        }
    }

    var softBackground: Color {
        accentColor.opacity(0.12)
    }
}

struct SectionCard<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
            )
    }
}
