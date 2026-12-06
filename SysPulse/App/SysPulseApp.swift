import SwiftUI
import UIKit

@main
struct SysPulseApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var engine = SystemTelemetryEngine()
    @State private var floatingManager = FloatingWindowManager()

    var body: some Scene {
        WindowGroup {
            MainTabView(engine: engine, floatingManager: floatingManager)
                .onAppear {
                    wireCallbacks()
                    engine.start()
                }
                .onChange(of: scenePhase) { _, newPhase in
                    switch newPhase {
                    case .active:
                        wireCallbacks()
                        engine.start()
                    case .background:
                        // Keep live sampling running while PiP floating window is active.
                        if !floatingManager.isActive && !floatingManager.isStarting {
                            engine.stop()
                        }
                    case .inactive:
                        break
                    @unknown default:
                        break
                    }
                }
        }
    }

    private func wireCallbacks() {
        engine.onMetricsUpdated = { [weak engine, weak floatingManager] in
            guard let engine, let floatingManager else { return }
            floatingManager.renderFrame(from: engine)
        }
        floatingManager.onDidStop = { [weak engine] in
            guard let engine else { return }
            if UIApplication.shared.applicationState == .background {
                engine.stop()
            }
        }
    }
}
