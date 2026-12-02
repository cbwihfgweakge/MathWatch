import SwiftUI

@main
struct MathWatchApp: App {
    @StateObject private var state = CalcState()
    @StateObject private var router = TabRouter()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(state)
                .environmentObject(router)
        }
    }
}
