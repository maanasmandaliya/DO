import Foundation
import SwiftData

/// A user-made group for tasks ("Work", "Home"…). Tasks point at it by `categoryID`,
/// so deleting a category simply leaves its tasks uncategorised.
@Model
final class TaskCategory {
    var id: UUID = UUID()
    var name: String = ""
    /// SF Symbol shown in the category's chip.
    var symbol: String = "folder.fill"
    /// 0xRRGGBB accent for the category.
    var colorHex: Int = 0x4D5BFF
    var sortIndex: Double = 0
    var createdAt: Date = Date()

    init(name: String, symbol: String = "folder.fill", colorHex: Int = 0x4D5BFF, sortIndex: Double = 0) {
        self.name = name
        self.symbol = symbol
        self.colorHex = colorHex
        self.sortIndex = sortIndex
    }
}

extension TaskCategory {
    static let palette: [Int] = [0x4D5BFF, 0x2EC5C9, 0x34C77B, 0xFFB020, 0xFF7A59, 0xFF4D6D, 0xB45CFF, 0x8E8E93]
    static let symbols: [String] = [
        "folder.fill", "briefcase.fill", "house.fill", "cart.fill", "person.fill", "heart.fill",
        "book.fill", "graduationcap.fill", "dumbbell.fill", "airplane", "dollarsign.circle.fill", "star.fill",
    ]
}
