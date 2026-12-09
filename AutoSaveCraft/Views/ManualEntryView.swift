import SwiftUI
import SwiftData

private extension String {
    static let zhCNLocaleID = "zh_Hans_CN"
}

struct ManualEntryView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var goals: [SavingsGoal]

    @State private var type: TransactionType = .expense
    @State private var amountText = ""
    @State private var merchant = ""
    @State private var category = "餐饮"
    @State private var date = Date()
    @State private var note = ""

    private let categories = ["餐饮", "交通", "购物", "日常", "银行", "其他"]

    private var parsedAmount: Decimal? {
        guard let value = Decimal(string: amountText.trimmingCharacters(in: .whitespacesAndNewlines)),
              value > 0 else {
            return nil
        }
        return value
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("交易详情") {
                    Picker("类型", selection: $type) {
                        ForEach(TransactionType.allCases, id: \.self) { item in
                            Text(item.displayName).tag(item)
                        }
                    }

                    TextField("金额（¥）", text: $amountText)
                        .keyboardType(.decimalPad)

                    TextField("商户", text: $merchant)

                    Picker("分类", selection: $category) {
                        ForEach(categories, id: \.self) { cat in
                            Text(cat).tag(cat)
                        }
                    }

                    DatePicker("日期", selection: $date)
                        .environment(\.locale, Locale(identifier: .zhCNLocaleID))

                    TextField("备注", text: $note)
                }
            }
            .navigationTitle("手动记账")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        saveTransaction()
                    }
                    .disabled(parsedAmount == nil)
                }
            }
        }
    }

    private func saveTransaction() {
        guard let amount = parsedAmount else { return }
        let trimmedMerchant = merchant.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalMerchant = trimmedMerchant.isEmpty ? "未知商户" : trimmedMerchant

        let transaction = Transaction(
            typeRaw: type.rawValue,
            statusRaw: ParseStatus.confirmed.rawValue,
            amount: amount,
            merchant: finalMerchant,
            category: category,
            date: date,
            rawText: "",
            isAutoParsed: false,
            dedupeKey: "",
            note: note.trimmingCharacters(in: .whitespacesAndNewlines)
        )

        modelContext.insert(transaction)
        try? modelContext.save()
        _ = try? SavingsEngine().apply(transaction: transaction, goals: goals, context: modelContext)
        dismiss()
    }
}
