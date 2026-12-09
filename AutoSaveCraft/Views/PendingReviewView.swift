import SwiftUI
import SwiftData

struct PendingReviewView: View {
    @Environment(\.modelContext) private var modelContext

    @Query(
        filter: #Predicate<Transaction> { $0.statusRaw == "pendingReview" },
        sort: \Transaction.date,
        order: .reverse
    )
    private var pendingTransactions: [Transaction]

    @Query private var goals: [SavingsGoal]

    var body: some View {
        Group {
            if pendingTransactions.isEmpty {
                ContentUnavailableView {
                    Label("待确认", systemImage: "checkmark.circle")
                } description: {
                    Text("没有待确认交易")
                }
            } else {
                List {
                    ForEach(pendingTransactions) { tx in
                        PendingTransactionSection(
                            transaction: tx,
                            onConfirm: { confirm(tx) },
                            onDelete: { delete(tx) }
                        )
                    }
                }
            }
        }
        .navigationTitle("待确认")
    }

    private func confirm(_ transaction: Transaction) {
        transaction.status = .confirmed
        transaction.dedupeKey = TransactionParser.dedupeKey(
            type: transaction.type,
            amount: transaction.amount,
            merchant: transaction.merchant,
            date: transaction.date
        )
        try? modelContext.save()
        _ = try? SavingsEngine().apply(transaction: transaction, goals: goals, context: modelContext)
    }

    private func delete(_ transaction: Transaction) {
        try? SavingsEngine().undo(transaction: transaction, goals: goals, context: modelContext)
        modelContext.delete(transaction)
        try? modelContext.save()
    }
}

private struct PendingTransactionSection: View {
    @Bindable var transaction: Transaction
    let onConfirm: () -> Void
    let onDelete: () -> Void

    @State private var amountText: String

    private let categories = ["餐饮", "交通", "购物", "日常", "银行", "其他"]

    init(transaction: Transaction, onConfirm: @escaping () -> Void, onDelete: @escaping () -> Void) {
        self.transaction = transaction
        self.onConfirm = onConfirm
        self.onDelete = onDelete
        _amountText = State(initialValue: NSDecimalNumber(decimal: transaction.amount).stringValue)
    }

    var body: some View {
        Section {
            Picker("类型", selection: Binding(
                get: { transaction.type },
                set: { transaction.type = $0 }
            )) {
                ForEach(TransactionType.allCases, id: \.self) { type in
                    Text(type.displayName).tag(type)
                }
            }

            HStack {
                Text("金额")
                Spacer()
                TextField("¥0.00", text: $amountText)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .onChange(of: amountText) { _, newValue in
                        if let decimal = Decimal(string: newValue.trimmingCharacters(in: .whitespacesAndNewlines)),
                           decimal >= 0 {
                            transaction.amount = decimal
                        }
                    }
            }

            HStack {
                Text("商户")
                Spacer()
                TextField("未知商户", text: $transaction.merchant)
                    .multilineTextAlignment(.trailing)
            }

            Picker("分类", selection: $transaction.category) {
                ForEach(categories, id: \.self) { cat in
                    Text(cat).tag(cat)
                }
            }

            if !transaction.rawText.isEmpty {
                Text(transaction.rawText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if !transaction.note.isEmpty {
                Text(transaction.note)
                    .font(.caption)
                    .foregroundStyle(.orange)
            }

            HStack(spacing: 12) {
                Button("删除", role: .destructive) {
                    onDelete()
                }
                .buttonStyle(.bordered)
                .frame(maxWidth: .infinity)

                Button("确认") {
                    onConfirm()
                }
                .buttonStyle(.borderedProminent)
                .frame(maxWidth: .infinity)
            }
            .padding(.vertical, 4)
        }
    }
}
