#if os(iOS) && canImport(AlarmKit)
import AlarmKit

/// The metadata type of seni's wake-up alarms. Shared by the app (which schedules them) and the
/// widget extension (which draws their Live Activity): AlarmKit matches the two by this type.
@available(iOS 26.0, *)
public struct SeniAlarmMeta: AlarmMetadata {
    public init() {}
}
#endif
