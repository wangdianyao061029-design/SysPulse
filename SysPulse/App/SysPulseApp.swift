import SwiftUI

@main
struct SysPulseApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var engine = SystemTelemetryEngine()

    var body: some Scene {
        WindowGroup {
            DashboardView(engine: engine)
                .onAppear {
                    engine.start()
                }
                .onChange(of: scenePhase) { _, newPhase in
                    switch newPhase {
                    case .active:
                        engine.start()
                    case .background:
                        engine.stop()
                    case .inactive:
                        break
                    @unknown default:
                        break
                    }
                }
        }
    }
}
