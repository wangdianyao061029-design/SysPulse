import SwiftUI

enum AppTab: Hashable {
    case home
    case about
}

struct MainTabView: View {
    let engine: SystemTelemetryEngine
    @State private var selectedTab: AppTab = .home

    var body: some View {
        let _ = engine.appLanguage

        TabView(selection: $selectedTab) {
            Tab(
                L10n.tr("tab.home", fallback: "Home"),
                systemImage: "waveform.path.ecg",
                value: AppTab.home
            ) {
                DashboardView(engine: engine)
            }

            Tab(
                L10n.tr("tab.about", fallback: "About"),
                systemImage: "info.circle",
                value: AppTab.about
            ) {
                AboutView(engine: engine)
            }
        }
        .tabBarMinimizeBehavior(.automatic)
        .environment(\.locale, engine.appLanguage.locale)
    }
}
