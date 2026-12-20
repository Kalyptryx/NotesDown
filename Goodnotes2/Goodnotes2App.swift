import SwiftUI

@main
struct Goodnotes2App: App {
    @StateObject private var store = NotebookStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
        }
    }
}
