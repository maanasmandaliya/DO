import Foundation

/// Short, upbeat lines shown on the Live Activity when there's nothing left to do.
enum DOQuotes {
    static let all: [String] = [
        "Rest is productive too.",
        "Small steps still count.",
        "Breathe. You're doing great.",
        "A clear list, a clear mind.",
        "Enjoy the quiet.",
        "Be proud of today.",
        "Make room for joy.",
        "Slow down and smile.",
        "Good things take time.",
        "Your pace is perfect.",
        "Free time, unlocked.",
        "Progress, not perfection.",
        "You showed up. That matters.",
        "Today, you're enough.",
        "Go do something you love.",
    ]

    /// A random quote, different from `previous` when possible.
    static func random(excluding previous: String? = nil) -> String {
        let pool = all.filter { $0 != previous }
        return pool.randomElement() ?? all[0]
    }
}
