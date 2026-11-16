//
//  ContentView.swift
//  kauri
//
//  Created by Jonathan G on 15/11/2026.
//
import SwiftUI
import SwiftData

/// Home: sidebar of maps + the selected map.
/// Owns selection, the settings sheets, the tips walkthrough, and archiving/deleting
/// maps (so a removed map is never left on screen).
struct ContentView: View {
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<StudyMap> { !$0.isArchived }, sort: \StudyMap.createdAt)
    private var maps: [StudyMap]

    @State private var selection: StudyMap?
    /// In narrow windows the split view collapses; open on the map, not the list.
    @State private var compactColumn = NavigationSplitViewColumn.detail
    @State private var showTips = false
    @State private var settingsMap: StudyMap?
    @State private var showAppSettings = false
    /// Archive/delete requested from inside the map settings sheet; done once it closes.
    @State private var pendingRemoval: (map: StudyMap, archive: Bool)?
    @AppStorage(AppSettingsKey.hasSeenTips) private var hasSeenTips = false

    var body: some View {
        NavigationSplitView(preferredCompactColumn: $compactColumn) {
            SidebarView(
                selection: $selection,
                onPick: { compactColumn = .detail },
                onOpenMapSettings: { settingsMap = $0 },
                onOpenAppSettings: { showAppSettings = true },
                onArchive: { remove($0, archive: true) },
                onDelete: { remove($0, archive: false) }
            )
            .navigationSplitViewColumnWidth(300)   // fixed: the sidebar can't be resized
        } detail: {
            if let map = selection, map.modelContext != nil {
                MapScreen(map: map, showTips: $showTips, onOpenSettings: { settingsMap = map })
                    // A fresh screen per map: zoom resets and nothing animates across maps.
                    .id(map.persistentModelID)
            } else {
                Text("No maps")
                    .kauriFont(.body)
                    .foregroundStyle(KauriColor.muted)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(KauriColor.background.ignoresSafeArea())
            }
        }
        .tint(KauriColor.primary)
        .sheet(item: $settingsMap, onDismiss: performPendingRemoval) { map in
            MapSettingsView(
                map: map,
                onArchive: { pendingRemoval = (map, true); settingsMap = nil },
                onDelete: { pendingRemoval = (map, false); settingsMap = nil }
            )
        }
        .sheet(isPresented: $showAppSettings) {
            AppSettingsView(
                onShowTips: {
                    Task {
                        try? await Task.sleep(for: .milliseconds(400))
                        withAnimation { showTips = true }
                    }
                },
                onDelete: { remove($0, archive: false) }
            )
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
            // Keep a valid selection (e.g. a map was unarchived into an empty list).
            if selection == nil || !maps.contains(where: { $0 == selection }) {
                withoutAnimation { selection = maps.first }
            }
        }
        .onChange(of: showTips) { _, showing in
            if !showing { hasSeenTips = true }
        }
    }

    // MARK: Removing maps

    private func performPendingRemoval() {
        guard let pending = pendingRemoval else { return }
        pendingRemoval = nil
        remove(pending.map, archive: pending.archive)
    }

    /// Moves off the map first, then archives or deletes it.
    private func remove(_ map: StudyMap, archive: Bool) {
        guard map.modelContext != nil else { return }
        if selection == map {
            let others = maps.filter { $0 != map }
            let index = maps.firstIndex(of: map) ?? 0
            withoutAnimation { selection = others.isEmpty ? nil : others[min(index, others.count - 1)] }
        }
        // Let the screen move to the next map first, then archive/delete, so no
        // view is still showing (and reading) the map when it goes.
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(80))
            guard map.modelContext != nil else { return }
            if archive {
                map.isArchived = true
            } else {
                context.delete(map)
            }
            try? context.save()
        }
    }

    private func withoutAnimation(_ change: () -> Void) {
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t, change)
    }
}

#Preview {
    ContentView()
        .modelContainer(.preview)
}
