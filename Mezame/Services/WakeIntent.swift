#if canImport(AlarmKit)
import AlarmKit
import AppIntents
import Foundation

/// Runs when the user taps a button on the system alarm. Opens the app into the mini-game.
@available(iOS 26.0, *)
struct WakeIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "目覚めの物語へ"
    static var description = IntentDescription("アラームを止めて、目覚めのミニゲームを開きます。")
    static var openAppWhenRun: Bool = true

    @Parameter(title: "アラームID") var alarmID: String

    init() { alarmID = "" }
    init(alarmID: UUID) { self.alarmID = alarmID.uuidString }

    func perform() async throws -> some IntentResult {
        guard let id = UUID(uuidString: alarmID) else { return .result() }
        if let alarm = try AlarmManager.shared.alarms.first(where: { $0.id == id }), alarm.state == .alerting {
            try AlarmManager.shared.stop(id: id)
        }
        WakeMailbox.report(alarmID: id)
        return .result()
    }
}
#endif
