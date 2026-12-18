import SwiftUI

enum AppTab: Hashable {
    case home
    case about
}

struct MainTabView: View {
    @Environment(\.colorScheme) private var colorScheme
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
        .onAppear {
            floatingManager.updateColorScheme(colorScheme)
        }
        .onChange(of: colorScheme) { _, newScheme in
            floatingManager.updateColorScheme(newScheme)
        }
        .background(alignment: .bottomLeading) {
            // Hosts the VideoCall PiP source anchor inside the active UIWindow and observes live system appearance changes.
            PiPSourceAnchorView(
                onAttachedToWindow: { anchorView in
                    floatingManager.attachSourceAnchorView(anchorView, engine: engine)
                },
                onInterfaceStyleChanged: { style in
                    floatingManager.updateInterfaceStyle(style)
                }
            )
            .frame(width: 38, height: 30)
            .opacity(0.01)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}
