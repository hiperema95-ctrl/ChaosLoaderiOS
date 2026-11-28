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
            let pct = clampedPercent(context.state.progress)
            let accent = accentColor(for: context.state)

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 6) {
                        Image(systemName: statusIcon(for: context.state))
                            .font(.callout.weight(.bold))
                            .foregroundColor(accent)
                        Text(context.state.phase)
                            .font(.caption2.weight(.heavy))
                            .foregroundColor(accent)
                            .lineLimit(1)
                    }
                }

                DynamicIslandExpandedRegion(.trailing) {
                    Text("\(pct)%")
                        .font(.system(.title3, design: .rounded).weight(.black))
                        .foregroundColor(.white)
                        .monospacedDigit()
                }

                DynamicIslandExpandedRegion(.center) {
                    Text(context.attributes.modName)
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        ProgressView(value: min(max(context.state.progress, 0.0), 1.0))
                            .tint(accent)

                        HStack {
                            Text(bytesSummary(state: context.state, fallbackFilename: context.attributes.filename))
                                .font(.system(.caption2, design: .monospaced))
                                .foregroundColor(.white.opacity(0.8))
                                .lineLimit(1)

                            Spacer()

                            if !context.state.isFinished && !context.state.hasError && context.state.bytesPerSecond > 0 {
                                Text(formatSpeed(context.state.bytesPerSecond))
                                    .font(.system(.caption2, design: .monospaced).weight(.bold))
                                    .foregroundColor(Color(red: 0.220, green: 0.741, blue: 0.973))
                                    .monospacedDigit()
                            }
                        }
                    }
                }
            } compactLeading: {
                Image(systemName: statusIcon(for: context.state))
                    .font(.caption.weight(.bold))
                    .foregroundColor(accent)
            } compactTrailing: {
                Text("\(pct)%")
                    .font(.system(.caption2, design: .rounded).weight(.black))
                    .foregroundColor(accent)
                    .monospacedDigit()
            } minimal: {
                Gauge(value: min(max(context.state.progress, 0.0), 1.0)) {
                    Image(systemName: statusIcon(for: context.state))
                }
                .gaugeStyle(.accessoryCircularCapacity)
                .tint(accent)
            }
            .keylineTint(accent)
        }
    }

    @ViewBuilder
    private func lockScreenView(context: ActivityViewContext<ModDownloadActivityAttributes>) -> some View {
        let pct = clampedPercent(context.state.progress)
        let accent = accentColor(for: context.state)

        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 8) {
                Image(systemName: statusIcon(for: context.state))
                    .font(.headline.weight(.bold))
                    .foregroundColor(accent)

                VStack(alignment: .leading, spacing: 1) {
                    Text(context.attributes.modName)
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    Text(context.state.phase)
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
                    if !context.state.isFinished && !context.state.hasError && context.state.bytesPerSecond > 0 {
                        Text(formatSpeed(context.state.bytesPerSecond))
                            .font(.system(.caption2, design: .monospaced).weight(.bold))
                            .foregroundColor(Color(red: 0.220, green: 0.741, blue: 0.973))
                            .monospacedDigit()
                    }
                }
            }

            ProgressView(value: min(max(context.state.progress, 0.0), 1.0))
                .tint(accent)

            Text(bytesSummary(state: context.state, fallbackFilename: context.attributes.filename))
                .font(.system(.caption2, design: .monospaced))
                .foregroundColor(.white.opacity(0.78))
                .lineLimit(1)
        }
        .padding(14)
    }

    private func clampedPercent(_ value: Double) -> Int {
        max(0, min(100, Int((value * 100.0).rounded())))
    }

    private func accentColor(for state: ModDownloadActivityAttributes.ContentState) -> Color {
        if state.hasError { return .red }
        if state.isFinished { return Color(red: 0.204, green: 0.827, blue: 0.600) }
        return Color(red: 0.220, green: 0.741, blue: 0.973)
    }

    private func statusIcon(for state: ModDownloadActivityAttributes.ContentState) -> String {
        if state.hasError { return "exclamationmark.triangle.fill" }
        if state.isFinished { return "checkmark.circle.fill" }
        return "arrow.down.circle.fill"
    }

    private func bytesSummary(state: ModDownloadActivityAttributes.ContentState, fallbackFilename: String) -> String {
        if state.totalBytes > 0 {
            return "\(formatBytes(state.downloadedBytes)) / \(formatBytes(state.totalBytes)) · \(fallbackFilename)"
        }
        return fallbackFilename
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
