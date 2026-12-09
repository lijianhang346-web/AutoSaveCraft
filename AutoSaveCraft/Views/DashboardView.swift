import SwiftUI
import SwiftData

private extension String {
    static let zhCNLocaleID = "zh_Hans_CN"
}

struct DashboardView: View {
    @Environment(\.modelContext) private var modelContext

    @Query(
        filter: #Predicate<Transaction> { $0.statusRaw == "confirmed" },
        sort: \Transaction.date,
        order: .reverse
    )
    private var confirmedTransactions: [Transaction]

    @Query(
        filter: #Predicate<Transaction> { $0.statusRaw == "pendingReview" }
    )
    private var pendingTransactions: [Transaction]

    @Query private var deposits: [SavingsDeposit]
    @Query private var goals: [SavingsGoal]

    @State private var showingManualEntry = false

    private var totalBalance: Decimal {
        confirmedTransactions.reduce(Decimal.zero) { partial, tx in
            switch tx.type {
            case .income:
                return partial + tx.amount
            case .expense:
                return partial - tx.amount
            case .refund, .transfer:
                return partial
            }
        }
    }

    private var monthlyIncome: Decimal {
        let now = Date()
        let calendar = Calendar.current
        return confirmedTransactions
            .filter { $0.type == .income && calendar.isDate($0.date, equalTo: now, toGranularity: .month) }
            .reduce(Decimal.zero) { $0 + $1.amount }
    }

    private var monthlyExpense: Decimal {
        let now = Date()
        let calendar = Calendar.current
        return confirmedTransactions
            .filter { $0.type == .expense && calendar.isDate($0.date, equalTo: now, toGranularity: .month) }
            .reduce(Decimal.zero) { $0 + $1.amount }
    }

    private var monthlySavings: Decimal {
        let now = Date()
        let calendar = Calendar.current
        return deposits
            .filter { calendar.isDate($0.date, equalTo: now, toGranularity: .month) }
            .reduce(Decimal.zero) { $0 + $1.amount }
    }

    private var recentTransactions: [Transaction] {
        Array(confirmedTransactions.prefix(20))
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    summaryCard
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }

                if !pendingTransactions.isEmpty {
                    Section {
                        NavigationLink {
                            PendingReviewView()
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(.orange)
                                Text("有 \(pendingTransactions.count) 笔待确认交易，点击处理")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }

                Section("最近交易") {
                    if recentTransactions.isEmpty {
                        Text("暂无交易，点击右上角 + 手动记账")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 24)
                    } else {
                        ForEach(recentTransactions) { tx in
                            transactionRow(tx)
                        }
                        .onDelete(perform: deleteTransactions)
                    }
                }
            }
            .navigationTitle("首页")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingManualEntry = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("手动记账")
                }
            }
            .sheet(isPresented: $showingManualEntry) {
                ManualEntryView()
            }
        }
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("总余额")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Text(formatCurrency(totalBalance))
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
            }

            Divider()

            HStack(spacing: 12) {
                statColumn(title: "本月收入", value: formatCurrency(monthlyIncome), color: .green)
                statColumn(title: "本月支出", value: formatCurrency(monthlyExpense), color: .red)
                statColumn(title: "累计储蓄", value: formatCurrency(monthlySavings), color: .blue)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func statColumn(title: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func transactionRow(_ tx: Transaction) -> some View {
        HStack(spacing: 12) {
            Image(systemName: iconName(for: tx.category))
                .font(.body.weight(.semibold))
                .foregroundStyle(tx.type == .income ? .green : .blue)
                .frame(width: 36, height: 36)
                .background(Color(.tertiarySystemFill))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(tx.merchant)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                Text("\(tx.category) · \(formatDate(tx.date))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Text(signedAmount(for: tx))
                .font(.body.weight(.semibold))
                .foregroundStyle(tx.type == .income || tx.type == .refund ? .green : .red)
        }
        .padding(.vertical, 2)
    }

    private func deleteTransactions(at offsets: IndexSet) {
        let engine = SavingsEngine()
        for index in offsets {
            let tx = recentTransactions[index]
            try? engine.undo(transaction: tx, goals: goals, context: modelContext)
            modelContext.delete(tx)
        }
        try? modelContext.save()
    }

    private func iconName(for category: String) -> String {
        switch category {
        case "餐饮": return "fork.knife"
        case "交通": return "car.fill"
        case "购物": return "bag.fill"
        case "日常": return "house.fill"
        case "银行": return "building.columns.fill"
        default: return "creditcard.fill"
        }
    }

    private func signedAmount(for tx: Transaction) -> String {
        let formatted = formatCurrency(tx.amount)
        switch tx.type {
        case .income, .refund:
            return "+\(formatted)"
        case .expense:
            return "-\(formatted)"
        case .transfer:
            return formatted
        }
    }

    private func formatCurrency(_ amount: Decimal) -> String {
        let number = amount.formatted(
            .number.precision(.fractionLength(2)).locale(Locale(identifier: .zhCNLocaleID))
        )
        return "¥\(number)"
    }

    private func formatDate(_ date: Date) -> String {
        date.formatted(
            .dateTime.month().day().hour().minute().locale(Locale(identifier: .zhCNLocaleID))
        )
    }
}
