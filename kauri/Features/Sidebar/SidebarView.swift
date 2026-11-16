import SwiftUI
import SwiftData

/// Chat-app style sidebar: "New map", the list of maps, and the profile row.
/// Matches the sidebar in design/mockups/iPad-Home.dc.html.
struct SidebarView: View {
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<StudyMap> { !$0.isArchived }, sort: \StudyMap.createdAt)
    private var maps: [StudyMap]
    @Query private var allMaps: [StudyMap]
    @AppStorage(AppSettingsKey.profileName) private var profileName = ""

    @Binding var selection: StudyMap?
    /// Called after a map is picked, so a collapsed (narrow) layout can show the map.
    var onPick: () -> Void = {}
    var onOpenMapSettings: (StudyMap) -> Void = { _ in }
    var onOpenAppSettings: () -> Void = {}
    var onArchive: (StudyMap) -> Void = { _ in }
    var onDelete: (StudyMap) -> Void = { _ in }

    @State private var renaming: StudyMap?
    @State private var draftName = ""
    @State private var deleting: StudyMap?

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

                // Skip a map that's mid-delete (never read a deleted model).
                ForEach(maps.filter { $0.modelContext != nil && !$0.isDeleted }) { map in
                    MapRow(
                        map: map,
                        isSelected: map == selection,
                        onSelect: { select(map) },
                        onRename: { startRename(map) },
                        onSettings: { select(map); onOpenMapSettings(map) },
                        onArchive: { onArchive(map) },
                        onDelete: { deleting = map }
                    )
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
        .safeAreaInset(edge: .bottom) {
            ProfileRow(name: profileName, onSettings: onOpenAppSettings)
        }
        .alert("Rename map", isPresented: isRenaming) {
            TextField("Name", text: $draftName)
            Button("Save") { commitRename() }
            Button("Cancel", role: .cancel) { renaming = nil }
        }
        .alert("Delete \(deleting?.name ?? "map")?", isPresented: isDeleting) {
            Button("Delete", role: .destructive) {
                if let map = deleting { onDelete(map) }
                deleting = nil
            }
            Button("Cancel", role: .cancel) { deleting = nil }
        } message: {
            Text("Its nodes, links and questions go too. This can't be undone.")
        }
    }

    // MARK: Actions

    /// Switch instantly: no animation between maps.
    private func select(_ map: StudyMap) {
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) { selection = map }
        onPick()
    }

    private func newMap() {
        let map = StudyMap.makeNew(name: StudyMap.uniqueNewName(existing: allMaps.map(\.name)))
        context.insert(map)
        try? context.save()
        select(map)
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

    private var isDeleting: Binding<Bool> {
        Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } })
    }
}

// MARK: - Rows

private struct MapRow: View {
    let map: StudyMap
    let isSelected: Bool
    let onSelect: () -> Void
    let onRename: () -> Void
    let onSettings: () -> Void
    let onArchive: () -> Void
    let onDelete: () -> Void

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
                Menu { menuItems } label: {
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
        .contextMenu { menuItems }
    }

    @ViewBuilder
    private var menuItems: some View {
        Button("Rename", systemImage: "pencil", action: onRename)
        Button("Map settings", systemImage: "slider.horizontal.3", action: onSettings)
        Button("Archive", systemImage: "archivebox", action: onArchive)
        Divider()
        Button("Delete", systemImage: "trash", role: .destructive, action: onDelete)
    }
}

/// Profile + general settings at the bottom of the sidebar.
private struct ProfileRow: View {
    let name: String
    let onSettings: () -> Void

    private var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? "You" : trimmed
    }

    var body: some View {
        HStack(spacing: 12) {
            Text(String(displayName.prefix(1)).uppercased())
                .kauriFont(.cardTitle)
                .foregroundStyle(KauriColor.surface)
                .frame(width: 34, height: 34)
                .background(KauriColor.primary, in: Circle())
                .accessibilityHidden(true)
            Text(displayName)
                .kauriFont(.action)
                .foregroundStyle(KauriColor.ink)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onSettings) {
                Image(systemName: "gearshape")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(KauriColor.muted)
                    .frame(width: KauriMetrics.minTap, height: KauriMetrics.minTap)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Settings")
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
