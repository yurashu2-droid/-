import Foundation

/// Decides which ending the user earned from the moment they finished the mini-game.
public enum WakeJudge {
    public static let maxSnoozes = 3

    /// - Parameters:
    ///   - elapsed: seconds from the moment this ring started to the moment the mini-game was cleared.
    ///   - zones: upper bounds of the ★★★ / ★★ / ★ zones.
    ///   - snoozes: how many times this morning's alarm was snoozed before this ring.
    public static func rank(elapsed: Double, zones: [Double], snoozes: Int) -> Int {
        guard zones.count == 3 else { return 0 }
        var rank: Int
        switch elapsed {
        case ..<zones[0]: rank = 3
        case ..<zones[1]: rank = 2
        case ..<zones[2]: rank = 1
        default: rank = 0
        }
        // A snoozed morning can still be rescued, but never with the best endings.
        if snoozes > 0 { rank = min(rank, 1) }
        return rank
    }
}

/// The mini-game's outcome, shown on the result card.
public struct GameScore: Codable, Equatable, Sendable {
    public var hits: Int
    public var perfects: Int
    public var taps: Int
    public var label: String

    public init(hits: Int, perfects: Int, taps: Int, label: String) {
        self.hits = hits; self.perfects = perfects; self.taps = taps; self.label = label
    }
}
