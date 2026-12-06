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
            DashboardView(engine: engine)
                .tabItem {
                    Label(
                        L10n.tr("tab.home", fallback: "Home"),
                        systemImage: "waveform.path.ecg"
                    )
                }
                .tag(AppTab.home)

            AboutView(engine: engine)
                .tabItem {
                    Label(
                        L10n.tr("tab.about", fallback: "About"),
                        systemImage: "info.circle"
                    )
                }
                .tag(AppTab.about)
        }
        .environment(\.locale, engine.appLanguage.locale)
    }
}
