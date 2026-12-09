import Foundation
import SwiftData

@Model
final class SavingsGoal {
    @Attribute(.unique) var id: UUID
    var title: String
    var targetAmount: Decimal
    var currentAmount: Decimal
    var targetDate: Date
    var iconName: String
    var colorHex: String
    var autoSaveRuleData: Data?

    init(
        id: UUID = UUID(),
        title: String,
        targetAmount: Decimal,
        currentAmount: Decimal = 0,
        targetDate: Date = Date(),
        iconName: String = "target",
        colorHex: String = "#0A84FF",
        autoSaveRule: AutoSaveRule? = nil
    ) {
        self.id = id
        self.title = title
        self.targetAmount = targetAmount
        self.currentAmount = currentAmount
        self.targetDate = targetDate
        self.iconName = iconName
        self.colorHex = colorHex
        self.autoSaveRuleData = autoSaveRule.flatMap { try? JSONEncoder().encode($0) }
    }

    var autoSaveRule: AutoSaveRule? {
        get {
            guard let data = autoSaveRuleData else { return nil }
            return try? JSONDecoder().decode(AutoSaveRule.self, from: data)
        }
        set {
            autoSaveRuleData = newValue.flatMap { try? JSONEncoder().encode($0) }
        }
    }

    var progress: Double {
        guard targetAmount > 0 else { return 0 }
        let ratio = NSDecimalNumber(decimal: currentAmount)
            .dividing(by: NSDecimalNumber(decimal: targetAmount))
            .doubleValue
        return min(max(ratio, 0), 1)
    }
}
