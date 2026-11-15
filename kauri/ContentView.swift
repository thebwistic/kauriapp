//
//  ContentView.swift
//  kauri
//
//  Created by Jonathan G on 15/11/2026.
//
import SwiftUI
import SwiftData

/// Home: sidebar of maps + the selected map. Owns the tips walkthrough and settings sheet.
struct ContentView: View {
    @Query(filter: #Predicate<StudyMap> { !$0.isArchived }, sort: \StudyMap.createdAt)
    private var maps: [StudyMap]
    @State private var selection: StudyMap?
    /// In narrow windows the split view collapses; open on the map, not the list.
    @State private var compactColumn = NavigationSplitViewColumn.detail
    @State private var columns = NavigationSplitViewVisibility.automatic
    @State private var showTips = false
    @State private var showSettings = false
    @AppStorage("hasSeenTips") private var hasSeenTips = false

    var body: some View {
        NavigationSplitView(columnVisibility: $columns, preferredCompactColumn: $compactColumn) {
            SidebarView(
                selection: $selection,
                onPick: { compactColumn = .detail },
                onOpenSettings: { if selection != nil { showSettings = true } }
            )
            .navigationSplitViewColumnWidth(min: 260, ideal: 300, max: 340)
        } detail: {
            if let map = selection {
                MapScreen(map: map, showTips: $showTips, onOpenSettings: { showSettings = true })
            } else {
                Text("No maps")
                    .kauriFont(.body)
                    .foregroundStyle(KauriColor.muted)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(KauriColor.background.ignoresSafeArea())
            }
        }
        .tint(KauriColor.primary)
        .sheet(isPresented: $showSettings) {
            if let map = selection { MapSettingsView(map: map) }
        }
        .onAppear {
            if selection == nil { selection = maps.first }
            // First launch: walk through the info cards.
            if !hasSeenTips, selection != nil {
                Task {
                    try? await Task.sleep(for: .milliseconds(600))
                    withAnimation { showTips = true }
                }
            }
        }
        .onChange(of: maps) { _, maps in
            // Keep a valid selection if the selected map disappears (deleted).
            if let s = selection, s.modelContext == nil || (s.isArchived == false && !maps.contains(s)) {
                selection = maps.first
            }
            if selection == nil { selection = maps.first }
        }
        .onChange(of: showTips) { _, showing in
            // Hide the sidebar so the cards can point at a full-width map.
            withAnimation { columns = showing ? .detailOnly : .automatic }
            if !showing { hasSeenTips = true }
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(.preview)
}
