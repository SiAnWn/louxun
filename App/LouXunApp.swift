import SwiftUI

@main
struct LouXunApp: App {
    @StateObject private var library = Library.shared

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(library)
                .preferredColorScheme(.dark)
                .task { library.load() }
        }
    }
}