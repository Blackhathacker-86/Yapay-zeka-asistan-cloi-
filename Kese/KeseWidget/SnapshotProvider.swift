import WidgetKit

struct SnapshotEntry: TimelineEntry {
    let date: Date
    /// nil until the app has written its first snapshot (or when App Groups are not set up).
    let snapshot: WidgetSnapshot?
}

/// Reads the snapshot the app writes to the App Group. The app reloads the timelines after every change;
/// an extra entry at midnight resets "today" (and the month on the 1st) without opening the app.
struct SnapshotProvider: TimelineProvider {
    func placeholder(in context: Context) -> SnapshotEntry {
        SnapshotEntry(date: .now, snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (SnapshotEntry) -> Void) {
        let stored = WidgetSnapshot.load()
        completion(SnapshotEntry(date: .now, snapshot: context.isPreview ? (stored ?? .placeholder) : stored))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotEntry>) -> Void) {
        let now = Date()
        let snapshot = WidgetSnapshot.load()
        let midnight = now.startOfDay.adding(days: 1)
        let entries = [
            SnapshotEntry(date: now, snapshot: snapshot),
            SnapshotEntry(date: midnight, snapshot: snapshot)
        ]
        completion(Timeline(entries: entries, policy: .after(midnight.addingTimeInterval(60))))
    }
}
