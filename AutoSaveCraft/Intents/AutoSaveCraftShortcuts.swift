import AppIntents

struct AutoSaveCraftShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LogTransactionIntent(),
            phrases: [
                "用 \(.applicationName) 记账",
                "Log transaction in \(.applicationName)"
            ],
            shortTitle: "记录交易",
            systemImageName: "yensign.circle"
        )
    }
}
