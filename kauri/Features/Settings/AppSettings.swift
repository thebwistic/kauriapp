import SwiftUI
import SwiftData

/// Keys for app-wide preferences (stored in UserDefaults via @AppStorage).
enum AppSettingsKey {
    static let profileName = "profileName"
    static let defaultStrictness = "defaultStrictness"
    static let defaultAISuggestions = "defaultAISuggestions"
    static let hasSeenTips = "hasSeenTips"
}

/// General settings, from the gear at the bottom of the sidebar.
/// Per-map settings live on each map's toolbar instead.
struct AppSettingsView: View {
    var onShowTips: () -> Void = {}
    var onDelete: (StudyMap) -> Void = { _ in }

    @AppStorage(AppSettingsKey.profileName) private var profileName = ""
    @AppStorage(AppSettingsKey.defaultStrictness) private var defaultStrictness = Strictness.standard.rawValue
    @AppStorage(AppSettingsKey.defaultAISuggestions) private var defaultAISuggestions = true

    @Query(filter: #Predicate<StudyMap> { $0.isArchived }, sort: \StudyMap.createdAt)
    private var archived: [StudyMap]

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var deleting: StudyMap?

    var body: some View {
        NavigationStack {
            Form {
                Section("You") {
                    TextField("Your name", text: $profileName)
                        .textContentType(.givenName)
                        .submitLabel(.done)
                }

                Section {
                    Picker("Strictness", selection: $defaultStrictness) {
                        ForEach(Strictness.allCases, id: \.self) { Text($0.title).tag($0.rawValue) }
                    }
                    Toggle("AI suggestions", isOn: $defaultAISuggestions)
                } header: {
                    Text("New maps")
                } footer: {
                    Text("Each map can change these in its own settings.")
                }

                Section("Help") {
                    Button("Show tips again") {
                        dismiss()
                        onShowTips()
                    }
                }

                Section {
                    if archived.isEmpty {
                        Text("No archived maps.")
                            .foregroundStyle(KauriColor.muted)
                    }
                    ForEach(archived.filter { $0.modelContext != nil && !$0.isDeleted }) { map in
                        HStack {
                            Text(map.name).lineLimit(1)
                            Spacer()
                            Button("Unarchive") { map.isArchived = false }
                                .buttonStyle(.borderless)
                        }
                        .swipeActions {
                            Button("Delete", role: .destructive) { deleting = map }
                        }
                        .contextMenu {
                            Button("Unarchive", systemImage: "tray.and.arrow.up") { map.isArchived = false }
                            Button("Delete", systemImage: "trash", role: .destructive) { deleting = map }
                        }
                    }
                } header: {
                    Text("Archived maps")
                }

                Section("About") {
                    LabeledContent("Version", value: Self.version)
                }

                #if DEBUG
                Section {
                    Button("Age all nodes by 1 day") { DebugTools.ageAllNodes(by: 1, in: context) }
                    Button("Age all nodes by 7 days") { DebugTools.ageAllNodes(by: 7, in: context) }
                } header: {
                    Text("Debug")
                } footer: {
                    Text("Pretends time has passed so you can watch nodes fade. Test builds only.")
                }
                #endif
            }
            .scrollContentBackground(.hidden)
            .background(KauriColor.background.ignoresSafeArea())
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .alert("Delete \(deleting?.name ?? "map")?",
                   isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } })) {
                Button("Delete", role: .destructive) {
                    if let map = deleting { onDelete(map) }
                    deleting = nil
                }
                Button("Cancel", role: .cancel) { deleting = nil }
            } message: {
                Text("This can't be undone.")
            }
        }
        .tint(KauriColor.primary)
    }

    static var version: String {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let b = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(v) (\(b))"
    }
}

extension StudyMap {
    /// A new map using the user's defaults from general settings.
    static func makeNew(name: String) -> StudyMap {
        let defaults = UserDefaults.standard
        let strictness = defaults.string(forKey: AppSettingsKey.defaultStrictness)
            .flatMap(Strictness.init(rawValue:)) ?? .standard
        let map = StudyMap(name: name, strictness: strictness)
        map.aiSuggestionsOn = defaults.object(forKey: AppSettingsKey.defaultAISuggestions) as? Bool ?? true
        return map
    }

    /// "New map", or "New map 2", "New map 3"… if taken.
    static func uniqueNewName(existing: [String]) -> String {
        let base = "New map"
        let taken = Set(existing)
        if !taken.contains(base) { return base }
        var n = 2
        while taken.contains("\(base) \(n)") { n += 1 }
        return "\(base) \(n)"
    }
}

#Preview {
    AppSettingsView().modelContainer(.preview)
}
