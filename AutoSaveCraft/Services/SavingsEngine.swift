import Foundation
import SwiftData

struct SavingsEngine {
    @MainActor
    func apply(transaction: Transaction, goals: [SavingsGoal], context: ModelContext) throws -> [SavingsDeposit] {
        guard transaction.status == .confirmed else {
            return []
        }

        guard transaction.type == .income || transaction.type == .expense else {
            return []
        }

        let txID = transaction.id
        let descriptor = FetchDescriptor<SavingsDeposit>(
            predicate: #Predicate<SavingsDeposit> { $0.linkedTransactionID == txID }
        )
        let existingDeposits = try context.fetch(descriptor)

        var created: [SavingsDeposit] = []

        for goal in goals {
            guard let rule = goal.autoSaveRule, rule.enabled else { continue }
            guard let rawAmount = computeDepositAmount(transaction: transaction, rule: rule), rawAmount > 0 else {
                continue
            }

            let source = rule.kind.rawValue
            let alreadyApplied = existingDeposits.contains {
                $0.linkedTransactionID == txID && $0.goalID == goal.id && $0.source == source
            }
            if alreadyApplied {
                continue
            }

            let remaining = goal.targetAmount - goal.currentAmount
            guard remaining > 0 else {
                continue
            }

            var finalAmount = rawAmount
            var note = ""
            if finalAmount > remaining {
                finalAmount = remaining
                note = "截断至目标额"
            }

            goal.currentAmount += finalAmount
            let deposit = SavingsDeposit(
                goalID: goal.id,
                amount: finalAmount,
                date: transaction.date,
                source: source,
                linkedTransactionID: txID,
                note: note
            )
            context.insert(deposit)
            created.append(deposit)
        }

        if !created.isEmpty {
            try context.save()
        }

        return created
    }

    @MainActor
    func undo(transaction: Transaction, goals: [SavingsGoal], context: ModelContext) throws {
        let txID = transaction.id
        let descriptor = FetchDescriptor<SavingsDeposit>(
            predicate: #Predicate<SavingsDeposit> { $0.linkedTransactionID == txID }
        )
        let deposits = try context.fetch(descriptor)
        guard !deposits.isEmpty else { return }

        for deposit in deposits {
            if let goal = goals.first(where: { $0.id == deposit.goalID }) {
                let updated = goal.currentAmount - deposit.amount
                goal.currentAmount = updated > 0 ? updated : 0
            }
            context.delete(deposit)
        }

        try context.save()
    }

    private func computeDepositAmount(transaction: Transaction, rule: AutoSaveRule) -> Decimal? {
        guard rule.value > 0 else { return nil }

        switch rule.kind {
        case .percentOfIncome:
            guard transaction.type == .income else { return nil }
            let raw = transaction.amount * rule.value / Decimal(100)
            return roundCurrency(raw)

        case .roundUpExpense:
            guard transaction.type == .expense else { return nil }
            let amountNumber = NSDecimalNumber(decimal: transaction.amount)
            let unitNumber = NSDecimalNumber(decimal: rule.value)
            let ceilHandler = NSDecimalNumberHandler(
                roundingMode: .up,
                scale: 0,
                raiseOnExactness: false,
                raiseOnOverflow: false,
                raiseOnUnderflow: false,
                raiseOnDivideByZero: false
            )
            let quotient = amountNumber.dividing(by: unitNumber)
            let ceiled = quotient.rounding(accordingToBehavior: ceilHandler)
            let target = ceiled.multiplying(by: unitNumber)
            let diff = target.subtracting(amountNumber).decimalValue
            return diff > 0 ? roundCurrency(diff) : nil
        }
    }

    private func roundCurrency(_ value: Decimal) -> Decimal {
        var source = value
        var result = Decimal()
        NSDecimalRound(&result, &source, 2, .bankers)
        return result
    }
}
