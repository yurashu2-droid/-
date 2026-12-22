import SwiftUI

/// The clock the ringing screen runs on: always the real one, except while
/// Tools/record_app.sh films the app in slow motion (debug builds only).
@MainActor
enum Pace {
    #if DEBUG
    static var slow: Double { Demo.slow }
    static var now: Date { Demo.now ?? Date() }
    #else
    static let slow = 1.0
    static var now: Date { Date() }
    #endif
}

extension Animation {
    @MainActor var paced: Animation { Pace.slow == 1 ? self : speed(1 / Pace.slow) }
}
