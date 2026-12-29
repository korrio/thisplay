import Foundation

/// Animate only a change that is visible at the precision of the label.
struct MeterChange {
    static let duration = 1.6
    let old: Double
    let new: Double
    let start: TimeInterval

    init?(from old: Double?, to new: Double?, at start: TimeInterval, reduceMotion: Bool) {
        guard !reduceMotion, let old, let new,
              String(format: "%.0f", old) != String(format: "%.0f", new) else { return nil }
        self.old = old
        self.new = new
        self.start = start
    }

    func frame(at now: TimeInterval) -> (value: Double, glow: Double)? {
        let elapsed = max(0, now - start)
        guard elapsed < Self.duration else { return nil }
        let t = min(1, elapsed / 0.65)
        let smooth = t * t * (3 - 2 * t)
        let glow = min(1, elapsed / 0.12) * min(1, (Self.duration - elapsed) / 0.75)
        return (old + (new - old) * smooth, glow)
    }
}
