import SwiftUI
import SwiftData

/// Chat-app style sidebar: "New map", the list of maps, and the profile row.
/// Matches the sidebar in design/mockups/iPad-Home.dc.html.
struct SidebarView: View {
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<StudyMap> { !$0.isArchived }, sort: \StudyMap.createdAt)
    private var maps: [StudyMap]
    @Query(filter: #Predicate<StudyMap> { $0.isArchived }, sort: \StudyMap.createdAt)
    private var archived: [StudyMap]

    @Binding var selection: StudyMap?
    /// Called after a map is picked, so a collapsed (narrow) layout can show the map.
    var onPick: () -> Void = {}
    /// Opens the per-map settings sheet for the selected map.
    var onOpenSettings: () -> Void = {}

    @State private var renaming: StudyMap?
    @State private var showArchived = false
    @State private var draftName = ""

    var body: some View {
        // Custom rows (not List selection) so the selected row is the mockup's
        // soft green tint, not the system highlight.
        ScrollView {
            VStack(alignment: .leading, spacing: 2) {
                Text("Maps")
                    .kauriFont(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(KauriColor.muted)
                    .padding(.leading, 12)
                    .padding(.bottom, 8)
                    .accessibilityAddTraits(.isHeader)

                ForEach(maps) { map in
                    MapRow(
                        map: map,
                        isSelected: map == selection,
                        onSelect: { selection = map; onPick() },
                        onRename: { startRename(map) },
                        onSettings: { selection = map; onOpenSettings() }
                    )
                }

                if !archived.isEmpty {
                    DisclosureGroup(isExpanded: $showArchived) {
                        ForEach(archived) { map in
                            MapRow(
                                map: map,
                                isSelected: map == selection,
                                onSelect: { selection = map; onPick() },
                                onRename: { startRename(map) },
                                onSettings: { selection = map; onOpenSettings() }
                            )
                            .opacity(0.7)
                        }
                    } label: {
                        Text("Archived")
                            .kauriFont(.caption)
                            .fontWeight(.semibold)
                            .foregroundStyle(KauriColor.muted)
                    }
                    .tint(KauriColor.muted)
                    .padding(.leading, 12)
                    .padding(.top, 16)
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 12)
        }
        .background(KauriColor.sidebar.ignoresSafeArea())
        .safeAreaInset(edge: .top, spacing: 12) {
            Button(action: newMap) {
                Label("New map", systemImage: "plus")
                    .labelStyle(SidebarLabelStyle())
            }
            .buttonStyle(.kauriOutline)
            .padding(.horizontal, 12)
            .padding(.top, 4)
        }
        .safeAreaInset(edge: .bottom) { ProfileRow(onSettings: onOpenSettings) }
        .alert("Rename map", isPresented: isRenaming) {
            TextField("Name", text: $draftName)
            Button("Save") { commitRename() }
            Button("Cancel", role: .cancel) { renaming = nil }
        }
    }

    // MARK: Actions

    private func newMap() {
        let map = StudyMap(name: "New map")
        context.insert(map)
        selection = map
        startRename(map)
    }

    private func startRename(_ map: StudyMap) {
        draftName = map.name
        renaming = map
    }

    private func commitRename() {
        let name = draftName.trimmingCharacters(in: .whitespacesAndNewlines)
        if let map = renaming, !name.isEmpty { map.name = name }
        renaming = nil
    }

    private var isRenaming: Binding<Bool> {
        Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })
    }
}

// MARK: - Rows

private struct MapRow: View {
    let map: StudyMap
    let isSelected: Bool
    let onSelect: () -> Void
    let onRename: () -> Void
    let onSettings: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Button(action: onSelect) {
                Text(map.name)
                    .kauriFont(isSelected ? .cardTitle : .body)
                    .foregroundStyle(isSelected ? KauriColor.node : KauriColor.ink)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, minHeight: KauriMetrics.minTap, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isSelected ? .isSelected : [])

            if isSelected {
                Menu {
                    Button("Rename", systemImage: "pencil", action: onRename)
                    Button("Settings", systemImage: "slider.horizontal.3", action: onSettings)
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(KauriColor.node)
                        .frame(width: KauriMetrics.minTap, height: KauriMetrics.minTap)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Map options")
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, isSelected ? 0 : 12)
        .frame(minHeight: KauriMetrics.minTap)
        .background(
            isSelected ? KauriColor.selectedRow : .clear,
            in: RoundedRectangle(cornerRadius: KauriMetrics.buttonRadius, style: .continuous)
        )
        .contextMenu {
            Button("Rename", systemImage: "pencil", action: onRename)
            Button("Settings", systemImage: "slider.horizontal.3", action: onSettings)
        }
    }
}

/// Profile + settings at the bottom of the sidebar.
/// The profile is a placeholder (no accounts yet). Settings opens the selected map's settings.
private struct ProfileRow: View {
    let onSettings: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Text("Y")
                .kauriFont(.cardTitle)
                .foregroundStyle(KauriColor.surface)
                .frame(width: 34, height: 34)
                .background(KauriColor.primary, in: Circle())
                .accessibilityHidden(true)
            Text("You")
                .kauriFont(.action)
                .foregroundStyle(KauriColor.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onSettings) {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(KauriColor.muted)
                    .frame(width: KauriMetrics.minTap, height: KauriMetrics.minTap)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Map settings")
        }
        .padding(.leading, 24)
        .padding(.trailing, 14)
        .frame(height: 56)
        .padding(.bottom, 8)
    }
}

/// Icon in primary green, 12pt gap, like the mockup's "New map" button.
private struct SidebarLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 12) {
            configuration.icon
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(KauriColor.primary)
            configuration.title
        }
    }
}

#Preview(traits: .fixedLayout(width: 300, height: 834)) {
    NavigationStack {
        SidebarView(selection: .constant(nil))
    }
    .modelContainer(.preview)
}
