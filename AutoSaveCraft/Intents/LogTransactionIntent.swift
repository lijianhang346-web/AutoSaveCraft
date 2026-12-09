import AppIntents
import Foundation
import SwiftData

struct LogTransactionIntent: AppIntent {
    static var title: LocalizedStringResource = "记录交易"
    static var description = IntentDescription("解析银行或支付通知，并保存为一笔交易。")
    static var openAppWhenRun: Bool = false

    @Parameter(title: "通知原文")
    var rawText: String

    static var parameterSummary: some ParameterSummary {
        Summary("记录 \(\.$rawText)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let context = SharedModelContainer.shared.mainContext
        let parser = TransactionParser()

        switch parser.parse(rawText) {
        case .failure:
            let failedTransaction = Transaction(
                typeRaw: TransactionType.expense.rawValue,
                statusRaw: ParseStatus.pendingReview.rawValue,
                amount: 0,
                merchant: "未知商户",
                category: "其他",
                date: Date(),
                rawText: rawText,
                isAutoParsed: true,
                dedupeKey: ""
            )
            context.insert(failedTransaction)
            try context.save()
            return .result(dialog: "无法解析，已存入待确认。")

        case .success(let parsed):
            let now = Date()
            let key = TransactionParser.dedupeKey(
                type: parsed.type,
                amount: parsed.amount,
                merchant: parsed.merchant,
                date: now
            )
            let keys = TransactionParser.dedupeKeys(
                type: parsed.type,
                amount: parsed.amount,
                merchant: parsed.merchant,
                date: now
            )

            let dedupeDescriptor = FetchDescriptor<Transaction>(
                predicate: #Predicate<Transaction> { keys.contains($0.dedupeKey) }
            )
            let existing = try context.fetch(dedupeDescriptor)

            if !existing.isEmpty {
                let duplicateCopy = Transaction(
                    typeRaw: parsed.type.rawValue,
                    statusRaw: ParseStatus.pendingReview.rawValue,
                    amount: parsed.amount,
                    merchant: parsed.merchant,
                    category: parsed.category,
                    date: now,
                    rawText: rawText,
                    isAutoParsed: true,
                    dedupeKey: "",
                    note: "疑似重复"
                )
                context.insert(duplicateCopy)
                try context.save()
                return .result(dialog: "疑似重复，已标记待确认。")
            }

            let transaction = Transaction(
                typeRaw: parsed.type.rawValue,
                statusRaw: parsed.status.rawValue,
                amount: parsed.amount,
                merchant: parsed.merchant,
                category: parsed.category,
                date: now,
                rawText: rawText,
                isAutoParsed: true,
                dedupeKey: key
            )
            context.insert(transaction)
            try context.save()

            if transaction.status == .confirmed {
                let goals = try context.fetch(FetchDescriptor<SavingsGoal>())
                _ = try SavingsEngine().apply(transaction: transaction, goals: goals, context: context)
            }

            let formattedAmount = parsed.amount.formatted(
                .number.precision(.fractionLength(2)).locale(Locale(identifier: "zh_Hans_CN"))
            )
            return .result(dialog: "已记录 ¥\(formattedAmount) · \(parsed.category) · \(parsed.merchant)")
        }
    }
}
