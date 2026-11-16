//
//  kauriApp.swift
//  kauri
//
//  Created by Jonathan G on 15/11/2026.
//

import SwiftUI
import SwiftData

@main
struct kauriApp: App {
    var sharedModelContainer: ModelContainer = {
        let configuration = ModelConfiguration(schema: ModelContainer.schema, isStoredInMemoryOnly: false)
        do {
            let container = try ModelContainer(for: ModelContainer.schema, configurations: [configuration])
            SampleData.seedIfEmpty(container.mainContext)
            MasteryMigration.migrateAll(in: container.mainContext)
            return container
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if CommandLine.arguments.contains("-gallery") {
                DesignSystemGallery()
            } else {
                ContentView()
            }
            #else
            ContentView()
            #endif
        }
        .modelContainer(sharedModelContainer)
    }
}
