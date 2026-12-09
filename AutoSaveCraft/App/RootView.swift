import SwiftUI

struct RootView: View {
    var body: some View {
        TabView {
            DashboardView()
                .tabItem {
                    Label("首页", systemImage: "chart.bar")
                }

            SavingsGoalView()
                .tabItem {
                    Label("储蓄", systemImage: "target")
                }

            ShortcutsGuideView()
                .tabItem {
                    Label("指南", systemImage: "book")
                }
        }
    }
}
