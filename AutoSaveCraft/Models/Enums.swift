import Foundation

enum TransactionType: String, Codable, CaseIterable {
    case expense
    case income
    case refund
    case transfer
}

enum ParseStatus: String, Codable, CaseIterable {
    case confirmed
    case pendingReview
    case failed
}

struct AutoSaveRule: Codable, Hashable {
    enum Kind: String, Codable, CaseIterable {
        case percentOfIncome
        case roundUpExpense
    }

    var kind: Kind
    var value: Decimal
    var enabled: Bool
}

extension TransactionType {
    var displayName: String {
        switch self {
        case .expense:
            return "支出"
        case .income:
            return "收入"
        case .refund:
            return "退款"
        case .transfer:
            return "转账"
        }
    }
}

extension AutoSaveRule.Kind {
    var displayName: String {
        switch self {
        case .percentOfIncome:
            return "按收入百分比存入"
        case .roundUpExpense:
            return "消费凑整存入"
        }
    }
}
