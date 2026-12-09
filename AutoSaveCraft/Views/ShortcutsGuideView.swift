import SwiftUI

struct ShortcutsGuideView: View {
    private let steps: [String] = [
        "打开“快捷指令”App → 自动化 → 右上角 +",
        "选择“收到信息”或“收到通知”（iOS 27+）",
        "设置过滤关键词：支出、消费、付款、扣款",
        "添加操作 → 搜索 \"AutoSaveCraft\" → “记录交易”",
        "将“通知原文”映射到信息/通知内容",
        "关闭“运行前询问”",
        "用一条示例短信测试"
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                            HStack(alignment: .top, spacing: 12) {
                                Text("\(index + 1)")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 24, height: 24)
                                    .background(Color.blue)
                                    .clipShape(Circle())

                                Text(step)
                                    .font(.subheadline)
                                    .foregroundStyle(.primary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                    warningBox("通知触发的自动化需要 iOS 27 及以上。iOS 17–26 仅短信自动化可靠，无法捕获微信 / 支付宝推送。")

                    warningBox("未签名 IPA 无法直接安装到非越狱 iPhone。请用 AltStore / Sideloadly 重签名，或使用付费开发者账号。")
                }
                .padding(16)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("快捷指令配置指南")
        }
    }

    private func warningBox(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text(message)
                .font(.footnote)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.orange.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
