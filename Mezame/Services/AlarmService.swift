import Foundation
import SwiftUI
import UserNotifications
#if canImport(AlarmKit)
import AlarmKit
import ActivityKit
#endif

enum AlarmServiceError: LocalizedError {
    case permissionDenied, noFutureDate
    var errorDescription: String? {
        switch self {
        case .permissionDenied: return "アラームの許可がありません。iPhoneの設定から、MEZAMEのアラームまたは通知を許可してください。"
        case .noFutureDate: return "次に鳴らす時刻を決められませんでした。時刻や曜日を選び直してください。"
        }
    }
}

#if canImport(AlarmKit)
@available(iOS 26.0, *)
struct WakeMetadata: AlarmMetadata {
    var scenario: String
    var isTest: Bool
}
#endif

/// Registers alarms with AlarmKit (iOS 26+) or, on older systems, local notifications.
@MainActor
final class AlarmService: NSObject {
    private var updatesTask: Task<Void, Never>?
    private let notifications = UNUserNotificationCenter.current()

    var usesAlarmKit: Bool {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) { return true }
        #endif
        return false
    }

    var modeLabel: String { usesAlarmKit ? "システムアラーム（AlarmKit）" : "通知モード（制限あり）" }
    var limitation: String {
        usesAlarmKit
        ? "ロック中はiOSのアラーム画面で鳴ります。「目覚める」を押すとミニゲームが始まります。"
        : "通知モードはサイレントや集中モードを突破しません。標準の時計アプリも併用してください。"
    }

    override init() { super.init(); notifications.delegate = self }

    /// Watches AlarmKit so a ring that starts while the app is alive is caught at its real start time.
    func observe() {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) {
            guard updatesTask == nil else { return }
            updatesTask = Task {
                for await alarms in AlarmManager.shared.alarmUpdates {
                    if Task.isCancelled { return }
                    for alarm in alarms where alarm.state == .alerting { WakeMailbox.report(alarmID: alarm.id) }
                }
            }
        }
        #endif
    }

    func requestAuthorization() async throws {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) {
            let state = try await AlarmManager.shared.requestAuthorization()
            guard state == .authorized else { throw AlarmServiceError.permissionDenied }
            return
        }
        #endif
        let allowed = try await notifications.requestAuthorization(options: [.alert, .sound])
        guard allowed else { throw AlarmServiceError.permissionDenied }
    }

    /// Registers the plan. Returns the plan as scheduled (one-shot plans get their fixed date).
    func schedule(_ proposed: AlarmPlan, scenario: Scenario, isTest: Bool = false, snoozes: Int = 0) async throws -> AlarmPlan {
        try proposed.validate()
        var plan = proposed
        guard plan.enabled else { return plan }
        if plan.weekdays.isEmpty, plan.oneShotDate == nil { plan.oneShotDate = plan.nextFire() }
        guard let next = plan.nextFire(), next > Date() else { throw AlarmServiceError.noFutureDate }
        try await requestAuthorization()
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) {
            try await scheduleAlarmKit(plan, scenario: scenario, next: next, isTest: isTest, snoozes: snoozes)
        } else {
            try await scheduleNotifications(plan, scenario: scenario, next: next, isTest: isTest)
        }
        #else
        try await scheduleNotifications(plan, scenario: scenario, next: next, isTest: isTest)
        #endif
        WakeMailbox.register(RegisteredWake(
            id: plan.id, scenario: plan.scenario, isTest: isTest, snoozes: snoozes,
            expires: plan.weekdays.isEmpty ? next.addingTimeInterval(1800) : nil,
            plan: plan, fireDate: plan.weekdays.isEmpty ? next : nil))
        return plan
    }

    /// A one-shot ring `seconds` from now with the same scenario (tests and snoozes).
    func scheduleOneShot(after seconds: TimeInterval, scenario: Scenario, isTest: Bool, snoozes: Int) async throws {
        let date = Date().addingTimeInterval(seconds)
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        let plan = AlarmPlan(hour: parts.hour ?? 0, minute: parts.minute ?? 0, weekdays: [], enabled: true,
                             scenario: scenario.id, oneShotDate: date)
        _ = try await schedule(plan, scenario: scenario, isTest: isTest, snoozes: snoozes)
    }

    #if canImport(AlarmKit)
    @available(iOS 26.0, *)
    private func scheduleAlarmKit(_ plan: AlarmPlan, scenario: Scenario, next: Date, isTest: Bool, snoozes: Int) async throws {
        let schedule: Alarm.Schedule
        if plan.weekdays.isEmpty {
            schedule = .fixed(next)
        } else {
            let table: [Int: Locale.Weekday] = [1: .sunday, 2: .monday, 3: .tuesday, 4: .wednesday,
                                                 5: .thursday, 6: .friday, 7: .saturday]
            let days: [Locale.Weekday] = plan.weekdays.compactMap { table[$0] }
            schedule = .relative(.init(time: .init(hour: plan.hour, minute: plan.minute), repeats: .weekly(days)))
        }
        let title = isTest ? "【テスト】\(scenario.title)" : (scenario.cues.first?.text ?? scenario.title)
        let alert = AlarmPresentation.Alert(
            title: LocalizedStringResource(stringLiteral: title),
            stopButton: AlarmButton(text: "止める", textColor: .white, systemImageName: "stop.fill"),
            secondaryButton: AlarmButton(text: "目覚める", textColor: .white, systemImageName: "sunrise.fill"),
            secondaryButtonBehavior: .custom)
        let attributes = AlarmAttributes(
            presentation: AlarmPresentation(alert: alert),
            metadata: WakeMetadata(scenario: scenario.id.rawValue, isTest: isTest),
            tintColor: Color(red: 0.89, green: 0.75, blue: 0.45))
        let intent = WakeIntent(alarmID: plan.id)
        let config = AlarmManager.AlarmConfiguration.alarm(
            schedule: schedule, attributes: attributes,
            stopIntent: intent, secondaryIntent: intent,
            sound: .named(plan.soundName))
        _ = try await AlarmManager.shared.schedule(id: plan.id, configuration: config)
    }
    #endif

    private func scheduleNotifications(_ plan: AlarmPlan, scenario: Scenario, next: Date, isTest: Bool) async throws {
        let content = UNMutableNotificationContent()
        content.title = isTest ? "【テスト】\(scenario.title)" : scenario.title
        content.body = scenario.cues.first?.text ?? "目覚めの時間です。"
        content.sound = UNNotificationSound(named: UNNotificationSoundName(rawValue: plan.soundName))
        content.userInfo = ["alarmID": plan.id.uuidString]
        content.interruptionLevel = .timeSensitive
        if plan.weekdays.isEmpty {
            let interval = max(1, next.timeIntervalSinceNow)
            try await notifications.add(UNNotificationRequest(identifier: plan.id.uuidString, content: content,
                trigger: UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)))
        } else {
            var added: [String] = []
            do {
                for weekday in plan.weekdays {
                    let id = "\(plan.id.uuidString).\(weekday)"
                    let date = DateComponents(hour: plan.hour, minute: plan.minute, second: 0, weekday: weekday)
                    try await notifications.add(UNNotificationRequest(identifier: id, content: content,
                        trigger: UNCalendarNotificationTrigger(dateMatching: date, repeats: true)))
                    added.append(id)
                }
            } catch {
                notifications.removePendingNotificationRequests(withIdentifiers: added)
                throw error
            }
        }
    }

    func cancel(id: UUID) {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) {
            if (try? AlarmManager.shared.alarms.contains(where: { $0.id == id })) == true {
                try? AlarmManager.shared.cancel(id: id)
            }
        }
        #endif
        let ids = [id.uuidString] + (1...7).map { "\(id.uuidString).\($0)" }
        notifications.removePendingNotificationRequests(withIdentifiers: ids)
        notifications.removeDeliveredNotifications(withIdentifiers: ids)
        WakeMailbox.remove(id)
    }

    /// Stops the system sound once the in-app drama takes over.
    func silence(id: UUID) {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) {
            if let alarm = try? AlarmManager.shared.alarms.first(where: { $0.id == id }), alarm.state == .alerting {
                try? AlarmManager.shared.stop(id: id)
            }
        }
        #endif
        notifications.removeDeliveredNotifications(withIdentifiers: [id.uuidString] + (1...7).map { "\(id.uuidString).\($0)" })
    }

    func authorizationSummary() async -> String {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) {
            switch AlarmManager.shared.authorizationState {
            case .authorized: return "許可済み"
            case .denied: return "許可されていません"
            case .notDetermined: return "未確認（保存時に確認します）"
            @unknown default: return "設定を確認してください"
            }
        }
        #endif
        let settings = await notifications.notificationSettings()
        return settings.authorizationStatus == .authorized ? "通知は許可済み" : "通知が許可されていません"
    }
}

extension AlarmService: UNUserNotificationCenterDelegate {
    nonisolated private func receive(_ notification: UNNotification) {
        let info = notification.request.content.userInfo
        guard let raw = info["alarmID"] as? String, let id = UUID(uuidString: raw) else { return }
        // The delivery date is the exact moment it rang.
        WakeMailbox.report(alarmID: id, reportedAt: notification.date)
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        receive(notification)
        completionHandler([])
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        receive(response.notification)
        completionHandler()
    }
}
