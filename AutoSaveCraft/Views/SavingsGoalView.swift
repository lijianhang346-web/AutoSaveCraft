import SwiftUI
import SwiftData

private extension String {
    static let zhCNLocaleID = "zh_Hans_CN"
}

struct SavingsGoalView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \SavingsGoal.targetDate) private var goals: [SavingsGoal]

    @State private var showingCreateGoal = false
    @State private var selectedGoalForDeposit: SavingsGoal?
    @State private var depositAmountText = ""

    var body: some View {
        NavigationStack {
            Group {
                if goals.isEmpty {
                    ContentUnavailableView {
                        Label("储蓄目标", systemImage: "target")
                    } description: {
                        Text("还没有储蓄目标，点击新建目标开始")
                    } actions: {
                        Button("新建目标") {
                            showingCreateGoal = true
                        }
                        .buttonStyle(.borderedProminent)
                    }
                } else {
                    ScrollView {
                        LazyVStack(spacing: 14) {
                            ForEach(goals) { goal in
                                goalCard(goal)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                    }
                    .background(Color(.systemGroupedBackground))
                }
            }
            .navigationTitle("储蓄目标")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("新建目标") {
                        showingCreateGoal = true
                    }
                }
            }
            .sheet(isPresented: $showingCreateGoal) {
                CreateGoalSheet()
            }
            .sheet(item: $selectedGoalForDeposit) { goal in
                DepositSheet(goal: goal, amountText: $depositAmountText)
            }
        }
    }

    private func goalCard(_ goal: SavingsGoal) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: goal.iconName)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.blue)
                    .frame(width: 40, height: 40)
                    .background(Color.blue.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text(goal.title)
                        .font(.headline)
                    Text("目标日期：\(formatDate(goal.targetDate))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button("存入") {
                    depositAmountText = ""
                    selectedGoalForDeposit = goal
                }
                .buttonStyle(.bordered)
                .tint(.blue)
            }

            ProgressView(value: goal.progress)
                .tint(.blue)

            HStack {
                Text("已存 \(formatCurrency(goal.currentAmount)) / 目标 \(formatCurrency(goal.targetAmount))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(Int((goal.progress * 100).rounded()))%")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.blue)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func formatCurrency(_ amount: Decimal) -> String {
        let number = amount.formatted(
            .number.precision(.fractionLength(2)).locale(Locale(identifier: .zhCNLocaleID))
        )
        return "¥\(number)"
    }

    private func formatDate(_ date: Date) -> String {
        date.formatted(
            .dateTime.year().month().day().locale(Locale(identifier: .zhCNLocaleID))
        )
    }
}

private struct DepositSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let goal: SavingsGoal
    @Binding var amountText: String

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
                Section(goal.title) {
                    TextField("输入存入金额（¥）", text: $amountText)
                        .keyboardType(.decimalPad)
                }
            }
            .navigationTitle("存入")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        saveDeposit()
                    }
                    .disabled(parsedAmount == nil)
                }
            }
        }
    }

    private func saveDeposit() {
        guard let amount = parsedAmount else { return }
        let deposit = SavingsDeposit(
            goalID: goal.id,
            amount: amount,
            date: Date(),
            source: "manual",
            linkedTransactionID: UUID()
        )
        goal.currentAmount += amount
        modelContext.insert(deposit)
        try? modelContext.save()
        dismiss()
    }
}

private struct CreateGoalSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var title = ""
    @State private var targetAmountText = ""
    @State private var targetDate = Calendar.current.date(byAdding: .month, value: 6, to: Date()) ?? Date()
    @State private var iconName = "target"
    @State private var colorHex = "#0A84FF"

    private let iconOptions: [(label: String, symbol: String)] = [
        ("目标", "target"),
        ("应急", "shield.fill"),
        ("设备", "iphone"),
        ("旅行", "airplane")
    ]

    private let colorOptions: [(label: String, hex: String)] = [
        ("蓝色", "#0A84FF"),
        ("绿色", "#30D158"),
        ("橙色", "#FF9F0A")
    ]

    private var parsedTargetAmount: Decimal? {
        guard let value = Decimal(string: targetAmountText.trimmingCharacters(in: .whitespacesAndNewlines)),
              value > 0 else {
            return nil
        }
        return value
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("目标信息") {
                    TextField("标题", text: $title)
                    TextField("目标金额（¥）", text: $targetAmountText)
                        .keyboardType(.decimalPad)
                    DatePicker("目标日期", selection: $targetDate, displayedComponents: .date)
                        .environment(\.locale, Locale(identifier: .zhCNLocaleID))
                }

                Section("外观") {
                    Picker("图标", selection: $iconName) {
                        ForEach(iconOptions, id: \.symbol) { item in
                            Label(item.label, systemImage: item.symbol).tag(item.symbol)
                        }
                    }

                    Picker("颜色", selection: $colorHex) {
                        ForEach(colorOptions, id: \.hex) { item in
                            Text(item.label).tag(item.hex)
                        }
                    }
                }
            }
            .navigationTitle("新建目标")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        saveGoal()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || parsedTargetAmount == nil)
                }
            }
        }
    }

    private func saveGoal() {
        guard let targetAmount = parsedTargetAmount else { return }
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { return }

        let goal = SavingsGoal(
            title: trimmedTitle,
            targetAmount: targetAmount,
            currentAmount: 0,
            targetDate: targetDate,
            iconName: iconName,
            colorHex: colorHex
        )
        modelContext.insert(goal)
        try? modelContext.save()
        dismiss()
    }
}
