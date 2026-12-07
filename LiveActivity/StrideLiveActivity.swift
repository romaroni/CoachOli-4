import ActivityKit
import Foundation
import WidgetKit
import SwiftUI

private let olive = Color(red: 0.82, green: 0.08, blue: 0.07)
private let ivory = Color(red: 0.055, green: 0.06, blue: 0.07)

@main
struct StrideWidgets: WidgetBundle {
    var body: some Widget { StrideRunActivity() }
}
struct StrideRunActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RunActivityAttributes.self) { context in
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("COACH OLI · OLIVIA", systemImage: "figure.run").font(.caption.bold())
                    Spacer()
                    Text(context.isStale ? "Update delayed" : context.state.phase).font(.caption)
                }
                Text(context.attributes.title).font(.headline).lineLimit(1)
                HStack {
                    Text(context.state.blockTitle).lineLimit(1)
                    Spacer()
                    Text("\(context.state.percent)%").bold().monospacedDigit()
                }
                ProgressView(value: context.state.progress).tint(olive)
                Text("Interval \(context.state.blockNumber)/\(context.state.blockCount) · \(String(format: "%.2f", context.state.distanceMeters / 1000)) km")
                    .font(.caption)
            }
            .padding(16)
            .activityBackgroundTint(ivory)
            .activitySystemActionForegroundColor(olive)
            .foregroundStyle(Color.white)
            .widgetURL(URL(string: "stride://run"))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(context.isStale ? "Delayed" : context.state.phase, systemImage: "figure.run").font(.caption)
                }
                DynamicIslandExpandedRegion(.trailing) { Text("\(context.state.percent)%").bold().monospacedDigit() }
                DynamicIslandExpandedRegion(.center) { Text(context.state.blockTitle).font(.headline).lineLimit(1) }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 6) {
                        ProgressView(value: context.state.progress).tint(olive)
                        Text("Interval \(context.state.blockNumber) of \(context.state.blockCount)").font(.caption)
                    }
                }
            } compactLeading: {
                Image(systemName: context.state.phase == "Paused" ? "pause.fill" : "figure.run")
            } compactTrailing: {
                Text(context.isStale ? "…" : "\(context.state.percent)%").monospacedDigit().font(.caption)
            } minimal: {
                Text(context.isStale ? "…" : "\(context.state.percent)%").font(.caption2).monospacedDigit()
            }
            .widgetURL(URL(string: "stride://run"))
            .keylineTint(olive)
        }
    }
}
