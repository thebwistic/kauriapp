//
//  ContentView.swift
//  kauri
//
//  Created by Jonathan G on 15/11/2026.
//
import SwiftUI
import SwiftData

/// Home: sidebar of maps + the selected map with its toolbar and camera button.
struct ContentView: View {
    @Query(filter: #Predicate<StudyMap> { !$0.isArchived }, sort: \StudyMap.createdAt)
    private var maps: [StudyMap]
    @State private var selection: StudyMap?
    /// In narrow windows the split view collapses; open on the map, not the list.
    @State private var compactColumn = NavigationSplitViewColumn.detail

    var body: some View {
        NavigationSplitView(preferredCompactColumn: $compactColumn) {
            SidebarView(selection: $selection, onPick: { compactColumn = .detail })
                .navigationSplitViewColumnWidth(min: 260, ideal: 300, max: 340)
        } detail: {
            if let map = selection {
                MapScreen(map: map)
            } else {
                Text("No maps")
                    .kauriFont(.body)
                    .foregroundStyle(KauriColor.muted)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(KauriColor.background.ignoresSafeArea())
            }
        }
        .tint(KauriColor.primary)
        .onAppear { if selection == nil { selection = maps.first } }
        .onChange(of: maps) { _, maps in
            // Keep a valid selection if the selected map disappears.
            if let s = selection, !maps.contains(s) { selection = maps.first }
            if selection == nil { selection = maps.first }
        }
    }
}

/// One map: canvas, toolbar, camera button.
private struct MapScreen: View {
    let map: StudyMap

    var body: some View {
        MapCanvasView(map: map)
            .overlay {
                if map.nodes.isEmpty {
                    Text("Snap a question to start.")
                        .kauriFont(.body)
                        .foregroundStyle(KauriColor.muted)
                }
            }
            .overlay(alignment: .bottom) {
                KauriCameraButton { /* Capture flow: build step 6 */ }
                    .padding(.bottom, 24)
            }
            .mapToolbar(
                title: map.name,
                onTips: { /* Info cards: build step 7 */ },
                onArchive: { /* Question archive: build step 9 */ }
            )
    }
}

#Preview {
    ContentView()
        .modelContainer(.preview)
}
