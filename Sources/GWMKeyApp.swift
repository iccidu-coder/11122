import SwiftUI

@main
struct GWMKeyApp: App {
    @StateObject private var model = AppModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .onChange(of: scenePhase) { phase in
                    if phase == .active {
                        Task { await model.handleBecameActive() }
                    }
                }
        }
    }
}
