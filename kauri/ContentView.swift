//
//  ContentView.swift
//  kauri
//
//  Created by Jonathan G on 15/11/2026.
//
import SwiftUI
import SwiftData

/// Home: maps list + the map canvas with the camera button.
/// Sidebar and toolbar are placeholders until build step 4.
struct ContentView: View {
    @Query(filter: #Predicate<StudyMap> { !$0.isArchived }, sort: \StudyMap.createdAt)
    private var maps: [StudyMap]
    @State private var selection: StudyMap?

    var body: some View {
        NavigationSplitView {
            List(maps, selection: $selection) { map in
                NavigationLink(map.name, value: map)
            }
            .navigationTitle("Maps")
        } detail: {
            if let map = selection ?? maps.first {
                MapCanvasView(map: map)
                    .overlay(alignment: .bottom) {
                        KauriCameraButton { /* Capture flow: build step 6 */ }
                            .padding(.bottom, 24)
                    }
                    .navigationTitle(map.name)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbarBackground(.hidden, for: .navigationBar)
            } else {
                Text("No maps")
            }
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(.preview)
}
