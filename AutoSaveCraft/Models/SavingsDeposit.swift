import Foundation
import SwiftData

@Model
final class SavingsDeposit {
    @Attribute(.unique) var id: UUID
    var goalID: UUID
    var amount: Decimal
    var date: Date
    var source: String
    var linkedTransactionID: UUID
    var note: String

    init(
        id: UUID = UUID(),
        goalID: UUID,
        amount: Decimal,
        date: Date = Date(),
        source: String,
        linkedTransactionID: UUID = UUID(),
        note: String = ""
    ) {
        self.id = id
        self.goalID = goalID
        self.amount = amount
        self.date = date
        self.source = source
        self.linkedTransactionID = linkedTransactionID
        self.note = note
    }
}
