import SwiftUI

enum AppTab: Hashable {
    case home
    case about
}

struct MainTabView: View {
    let engine: SystemTelemetryEngine
    let floatingManager: FloatingWindowManager
    @State private var selectedTab: AppTab = .home

    var body: some View {
        let _ = engine.appLanguage

        TabView(selection: $selectedTab) {
            Tab(
                L10n.tr("tab.home", fallback: "Home"),
                systemImage: "waveform.path.ecg",
                value: AppTab.home
            ) {
                DashboardView(engine: engine, floatingManager: floatingManager)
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
        .background(alignment: .bottomLeading) {
            // Keeps AVSampleBufferDisplayLayer attached to an active UIWindow so PiP can launch immediately.
            PiPSampleBufferHostView(displayLayer: floatingManager.displayLayer) {
                floatingManager.prepareHostLayerIfNeeded(engine: engine)
            }
            .frame(width: 16, height: 9)
            .opacity(0.01)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}
