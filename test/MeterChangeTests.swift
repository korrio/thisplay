import Foundation

@main
struct MeterChangeTests {
    static func main() {
        func change(_ from: Double?, _ to: Double?, reduced: Bool = false) -> MeterChange? {
            MeterChange(from: from, to: to, at: 10, reduceMotion: reduced)
        }
        precondition(change(nil, 20) == nil && change(50, nil) == nil)
        precondition(change(15, 15) == nil && change(15.1, 15.2) == nil)
        precondition(change(0, 100, reduced: true) == nil)
        for (a, b) in [(0.0, 100.0), (32, 33), (100, 0)] {
            let animation = change(a, b)!
            precondition(animation.frame(at: 10)!.value == a)
            let middle = animation.frame(at: 10.3)!
            precondition(middle.glow > 0 && middle.value > min(a,b) && middle.value < max(a,b))
            precondition(animation.frame(at: 11)!.value == b)
            precondition(animation.frame(at: 12) == nil)
        }
        print("Meter transitions passed")
    }
}
