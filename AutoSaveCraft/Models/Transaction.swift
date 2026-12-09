import Foundation
import SwiftData

@Model
final class Transaction {
    @Attribute(.unique) var id: UUID
    var typeRaw: String
    var statusRaw: String
    var amount: Decimal
    var merchant: String
    var category: String
    var date: Date
    var rawText: String
    var isAutoParsed: Bool
    var dedupeKey: String
    var note: String

    init(
        id: UUID = UUID(),
        typeRaw: String = TransactionType.expense.rawValue,
        statusRaw: String = ParseStatus.confirmed.rawValue,
        amount: Decimal,
        merchant: String,
        category: String,
        date: Date = Date(),
        rawText: String = "",
        isAutoParsed: Bool = false,
        dedupeKey: String = "",
        note: String = ""
    ) {
        self.id = id
        self.typeRaw = typeRaw
        self.statusRaw = statusRaw
        self.amount = amount
        self.merchant = merchant
        self.category = category
        self.date = date
        self.rawText = rawText
        self.isAutoParsed = isAutoParsed
        self.dedupeKey = dedupeKey
        self.note = note
    }

    var type: TransactionType {
        get { TransactionType(rawValue: typeRaw) ?? .expense }
        set { typeRaw = newValue.rawValue }
    }

    var status: ParseStatus {
        get { ParseStatus(rawValue: statusRaw) ?? .failed }
        set { statusRaw = newValue.rawValue }
    }
}
