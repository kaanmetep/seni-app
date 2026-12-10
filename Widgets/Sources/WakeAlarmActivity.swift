#if canImport(AlarmKit)
import ActivityKit
import AlarmKit
import AppIntents
import SeniCore
import SeniDesign
import SwiftUI
import WidgetKit

/// The Live Activity of a seni wake-up alarm (Kaan 2026-12-10: a test alarm set for the next minute
/// never rang). AlarmKit wants the app's widget extension to answer for its AlarmAttributes; without
/// it the alert didn't show while the phone was in use.
@available(iOS 26.0, *)
struct WakeAlarmActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AlarmAttributes<SeniAlarmMeta>.self) { context in
            HStack(spacing: 14) {
                Image(systemName: "sun.max")
                    .font(.system(size: 24, weight: .light))
                    .foregroundStyle(Palette.ink)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Günaydın")
                        .font(Typography.display(26))
                        .foregroundStyle(Palette.ink)
                    Text("seni alarmı")
                        .font(.system(size: 13))
                        .foregroundStyle(Palette.mute)
                }
                Spacer(minLength: 0)
            }
            .padding(18)
            .activityBackgroundTint(Color.black.opacity(0.85))
        } dynamicIsland: { _ in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "sun.max").font(.system(size: 22, weight: .light))
                }
                DynamicIslandExpandedRegion(.center) {
                    Text("Günaydın").font(Typography.display(22))
                }
            } compactLeading: {
                Image(systemName: "sun.max")
            } compactTrailing: {
                Text("seni").font(.system(size: 12))
            } minimal: {
                Image(systemName: "sun.max")
            }
        }
    }
}
#endif
