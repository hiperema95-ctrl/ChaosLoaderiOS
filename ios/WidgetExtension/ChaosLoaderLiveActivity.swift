import ActivityKit
import SwiftUI
import WidgetKit

@main
struct ChaosLoaderWidgetBundle: WidgetBundle {
    var body: some Widget {
        ModDownloadLiveActivityWidget()
    }
}

struct ModDownloadLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ModDownloadActivityAttributes.self) { context in
            lockScreenView(context: context)
                .activityBackgroundTint(Color(red: 0.016, green: 0.067, blue: 0.210))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let state = context.state
            let pct = clampedPercent(state.progress)
            let accent = accentColor(for: state)
            let showQueueBadge = state.totalCount > 1 && !state.isFinished

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 5) {
                        Image(systemName: statusIcon(for: state))
                            .font(.callout.weight(.bold))
                            .foregroundColor(accent)
                        Text(state.phase)
                            .font(.caption2.weight(.heavy))
                            .foregroundColor(accent)
                            .lineLimit(1)
                    }
                }

                DynamicIslandExpandedRegion(.trailing) {
                    HStack(spacing: 5) {
                        if showQueueBadge {
                            Text("\(state.activeCount)/\(state.totalCount)")
                                .font(.system(.caption2, design: .rounded).weight(.black))
                                .foregroundColor(Color(red: 0.220, green: 0.741, blue: 0.973))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.white.opacity(0.14))
                                .clipShape(Capsule())
                        }
                        Text("\(pct)%")
                            .font(.system(.title3, design: .rounded).weight(.black))
                            .foregroundColor(.white)
                            .monospacedDigit()
                    }
                }

                DynamicIslandExpandedRegion(.center) {
                    Text(expandedTitle(for: state))
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        progressBar(for: state, accent: accent)

                        HStack {
                            Text(bytesSummary(state: state))
                                .font(.system(.caption2, design: .monospaced))
                                .foregroundColor(.white.opacity(0.82))
                                .lineLimit(1)

                            Spacer()

                            speedAndEtaView(for: state)
                        }
                    }
                }
            } compactLeading: {
                HStack(spacing: 3) {
                    Image(systemName: statusIcon(for: state))
                        .font(.caption.weight(.bold))
                        .foregroundColor(accent)
                    if showQueueBadge {
                        Text("\(state.activeCount)")
                            .font(.system(.caption2, design: .rounded).weight(.black))
                            .foregroundColor(.white)
                            .monospacedDigit()
                    }
                }
            } compactTrailing: {
                Text("\(pct)%")
                    .font(.system(.caption2, design: .rounded).weight(.black))
                    .foregroundColor(accent)
                    .monospacedDigit()
            } minimal: {
                Gauge(value: min(max(state.progress, 0.0), 1.0)) {
                    Image(systemName: statusIcon(for: state))
                }
                .gaugeStyle(.accessoryCircularCapacity)
                .tint(accent)
            }
            .keylineTint(accent)
        }
    }

    @ViewBuilder
    private func lockScreenView(context: ActivityViewContext<ModDownloadActivityAttributes>) -> some View {
        let state = context.state
        let pct = clampedPercent(state.progress)
        let accent = accentColor(for: state)

        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 8) {
                Image(systemName: statusIcon(for: state))
                    .font(.headline.weight(.bold))
                    .foregroundColor(accent)

                VStack(alignment: .leading, spacing: 1) {
                    Text(expandedTitle(for: state))
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    Text(state.phase)
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(accent)
                        .lineLimit(1)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 1) {
                    Text("\(pct)%")
                        .font(.system(.title3, design: .rounded).weight(.black))
                        .foregroundColor(.white)
                        .monospacedDigit()
                    speedAndEtaView(for: state)
                }
            }

            progressBar(for: state, accent: accent)

            Text(bytesSummary(state: state))
                .font(.system(.caption2, design: .monospaced))
                .foregroundColor(.white.opacity(0.78))
                .lineLimit(1)
        }
        .padding(14)
    }

    private func liveTimerRange(for state: ModDownloadActivityAttributes.ContentState) -> ClosedRange<Date>? {
        guard !state.isPaused,
              !state.isFinished,
              !state.hasError,
              let start = state.estimatedStartDate,
              let end = state.estimatedEndDate,
              end > start.addingTimeInterval(1.0) else {
            return nil
        }
        return start...end
    }

    @ViewBuilder
    private func progressBar(for state: ModDownloadActivityAttributes.ContentState, accent: Color) -> some View {
        if let range = liveTimerRange(for: state) {
            ProgressView(timerInterval: range, countsDown: false) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .tint(accent)
        } else {
            ProgressView(value: min(max(state.progress, 0.0), 1.0))
                .tint(accent)
        }
    }

    @ViewBuilder
    private func speedAndEtaView(for state: ModDownloadActivityAttributes.ContentState) -> some View {
        if !state.isFinished && !state.hasError && !state.isPaused {
            let range = liveTimerRange(for: state)
            HStack(spacing: 4) {
                if state.bytesPerSecond > 0 {
                    Text(formatSpeed(state.bytesPerSecond))
                        .font(.system(.caption2, design: .monospaced).weight(.bold))
                        .foregroundColor(Color(red: 0.220, green: 0.741, blue: 0.973))
                        .monospacedDigit()
                }
                if let range, range.upperBound > Date() {
                    if state.bytesPerSecond > 0 {
                        Text("·")
                            .font(.caption2.weight(.bold))
                            .foregroundColor(.white.opacity(0.45))
                    }
                    Text(timerInterval: range, countsDown: true)
                        .font(.system(.caption2, design: .monospaced).weight(.semibold))
                        .foregroundColor(.white.opacity(0.85))
                        .monospacedDigit()
                        .multilineTextAlignment(.trailing)
                        .frame(minWidth: 32, alignment: .trailing)
                }
            }
        }
    }

    private func expandedTitle(for state: ModDownloadActivityAttributes.ContentState) -> String {
        if state.totalCount > 1 && !state.isFinished {
            let remainingOthers = max(0, state.activeCount - 1)
            if remainingOthers > 0 {
                return "\(state.activeModName) (+\(remainingOthers))"
            }
            return "\(state.activeModName) (\(state.totalCount) mod)"
        }
        return state.activeModName
    }

    private func clampedPercent(_ value: Double) -> Int {
        max(0, min(100, Int((value * 100.0).rounded())))
    }

    private func accentColor(for state: ModDownloadActivityAttributes.ContentState) -> Color {
        if state.hasError { return .red }
        if state.isFinished { return Color(red: 0.204, green: 0.827, blue: 0.600) }
        if state.isPaused { return Color(red: 0.980, green: 0.749, blue: 0.141) }
        return Color(red: 0.220, green: 0.741, blue: 0.973)
    }

    private func statusIcon(for state: ModDownloadActivityAttributes.ContentState) -> String {
        if state.hasError { return "exclamationmark.triangle.fill" }
        if state.isFinished { return "checkmark.circle.fill" }
        if state.isPaused { return "pause.circle.fill" }
        return "arrow.down.circle.fill"
    }

    private func bytesSummary(state: ModDownloadActivityAttributes.ContentState) -> String {
        if state.totalBytes > 0 {
            return "\(formatBytes(state.downloadedBytes)) / \(formatBytes(state.totalBytes)) · \(state.filename)"
        }
        return state.filename
    }

    private func formatBytes(_ bytes: Int64) -> String {
        if bytes <= 0 { return "0 B" }
        let kb = Double(bytes) / 1024.0
        if kb < 1024.0 { return String(format: "%.1f KB", kb) }
        return String(format: "%.2f MB", kb / 1024.0)
    }

    private func formatSpeed(_ bytesPerSecond: Double) -> String {
        guard bytesPerSecond.isFinite, bytesPerSecond > 0 else { return "0 KB/s" }
        let kb = bytesPerSecond / 1024.0
        if kb < 1.0 { return "\(Int(bytesPerSecond.rounded())) B/s" }
        if kb < 1024.0 { return String(format: "%.0f KB/s", kb) }
        return String(format: "%.2f MB/s", kb / 1024.0)
    }
}
