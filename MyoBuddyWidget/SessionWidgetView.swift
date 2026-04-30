import SwiftUI
import WidgetKit

struct SessionWidgetView: View {
    let entry: SessionEntry

    var body: some View {
        Group {
            switch entry.state {
            case .idle: idleView
            case .running: runningView
            case .paused: pausedView
            }
        }
        .containerBackground(Color.appBackground, for: .widget)
    }

    // MARK: - Idle

    private var idleView: some View {
        VStack(spacing: Spacing.small) {
            mascotIcon
            Text("ready when you are")
                .font(.appBody)
                .foregroundStyle(Color.appText)
                .multilineTextAlignment(.center)
                .lineLimit(1)
            Text("tap to start")
                .font(.caption)
                .foregroundStyle(Color.appTextMuted)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Running

    private var runningView: some View {
        VStack(alignment: .leading, spacing: Spacing.xsmall) {
            if let endsAt = entry.endsAt {
                // Text(timerInterval:) auto-counts-down without us scheduling
                // another timeline entry; iOS re-renders this view as the
                // wall clock advances.
                Text(timerInterval: entry.date...endsAt, countsDown: true)
                    .font(.system(size: 36, weight: .light, design: .rounded).monospacedDigit())
                    .foregroundStyle(Color.appText)
                    .lineLimit(1)
            }
            if let task = entry.task, !task.isEmpty {
                Text(task)
                    .font(.appBody)
                    .lineLimit(1)
                    .foregroundStyle(Color.appTextMuted)
            }
            Spacer(minLength: 0)
            Text("session running")
                .font(.caption)
                .foregroundStyle(Color.appTextMuted)
        }
        .padding(Spacing.medium)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    // MARK: - Paused

    private var pausedView: some View {
        VStack(alignment: .leading, spacing: Spacing.xsmall) {
            HStack(spacing: Spacing.xsmall) {
                Image(systemName: "pause.circle")
                if let r = entry.pausedRemainingSeconds {
                    Text(String(format: "%02d:%02d", r / 60, r % 60))
                        .monospacedDigit()
                }
            }
            .font(.system(size: 28, weight: .light, design: .rounded))
            .foregroundStyle(Color.appText)

            if let task = entry.task, !task.isEmpty {
                Text(task)
                    .font(.appBody)
                    .lineLimit(1)
                    .foregroundStyle(Color.appTextMuted)
            }
            Spacer(minLength: 0)
            Text("paused")
                .font(.caption)
                .foregroundStyle(Color.appTextMuted)
        }
        .padding(Spacing.medium)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    // MARK: - Mascot

    private var mascotIcon: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16)
                .fill(LinearGradient(
                    colors: [.palettePink, .paletteLavender],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))
                .frame(width: 48, height: 48)
            Image(systemName: "sparkles")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(.white)
        }
    }
}
