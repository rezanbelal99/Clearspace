import Foundation

/// Runs hourly in the background (coalesced by macOS for battery) and decides whether to
/// remind, clean automatically, or warn about low space.
@MainActor
final class Scheduler {
    private unowned let model: AppModel
    private var activity: NSBackgroundActivityScheduler?

    init(model: AppModel) {
        self.model = model
    }

    func start() {
        guard activity == nil else { return }
        let activity = NSBackgroundActivityScheduler(identifier: "app.clearspace.Clearspace.maintenance")
        activity.repeats = true
        activity.interval = 60 * 60
        activity.tolerance = 15 * 60
        activity.qualityOfService = .utility
        activity.schedule { [weak self] completion in
            Task { @MainActor in
                await self?.tick()
                completion(.finished)
            }
        }
        self.activity = activity

        if Preferences.lastCleanDate == nil {
            // Start the reminder clock at first launch instead of nagging immediately.
            Preferences.lastCleanDate = .now
        }
        Task { await tick() }
    }

    func tick(now: Date = .now) async {
        model.monitor.refresh()
        checkLowSpace(now: now)

        let lastClean = Preferences.lastCleanDate ?? now

        if Preferences.autoCleanEnabled,
           now.timeIntervalSince(lastClean) >= Preferences.autoCleanInterval.seconds {
            let result = await model.autoClean()
            if result.removedBytes > 0 {
                Notifier.post(
                    id: "auto-clean",
                    title: "Freed \(ByteFormat.string(result.removedBytes))",
                    body: result.mode == .trash
                        ? "Clearspace moved caches and logs to the Trash."
                        : "Clearspace removed caches and logs."
                )
            }
            return
        }

        if Preferences.reminderEnabled {
            let interval = Preferences.reminderInterval.seconds
            let lastReminder = Preferences.lastReminderDate ?? .distantPast
            guard now.timeIntervalSince(lastClean) >= interval,
                  now.timeIntervalSince(lastReminder) >= interval else { return }

            await model.scan()
            let reclaimable = model.selectedTotal
            guard reclaimable > 500_000_000 else { return } // not worth a nudge under 500 MB
            Preferences.lastReminderDate = now
            Notifier.post(
                id: "reminder",
                title: "Time for a cleanup",
                body: "\(ByteFormat.string(reclaimable)) of caches and logs can be cleared."
            )
        }
    }

    private func checkLowSpace(now: Date) {
        guard Preferences.lowSpaceAlertEnabled else { return }
        let snapshot = model.monitor.snapshot
        guard snapshot.total > 0, snapshot.available < Preferences.lowSpaceThresholdBytes else { return }
        if let last = Preferences.lastLowSpaceAlertDate, now.timeIntervalSince(last) < 86_400 { return }
        Preferences.lastLowSpaceAlertDate = now
        Notifier.post(
            id: "low-space",
            title: "Your Mac is running low on space",
            body: "Only \(ByteFormat.string(snapshot.available)) is available. Open Clearspace to free some up."
        )
    }
}
