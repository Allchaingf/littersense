//
//  LitterSenseApp.swift
//  LitterSense
//
//  App entry point. Injects the single shared AppData store and applies
//  the persisted theme (default .dark — the app's warm-litter identity)
//  to the whole tree so it recolors instantly when changed in Settings.
//

import SwiftUI

@main
struct LitterSenseApp: App {
    @StateObject private var data = AppData()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(data)
                .preferredColorScheme(data.themeMode.colorScheme)
        }
    }
}
