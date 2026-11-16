import SwiftUI
import SwiftData
import UniformTypeIdentifiers

/// Per-map settings (the only settings in the app). See CLAUDE.md → Product rules.
struct MapSettingsView: View {
    @Bindable var map: StudyMap
    /// Archive / delete are done by the owner, which first moves off this map
    /// (so nothing keeps showing a map that's gone).
    var onArchive: () -> Void = {}
    var onDelete: () -> Void = {}

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var pendingSyllabus: Syllabus?
    @State private var confirm: Confirmation?

    private enum Confirmation: Identifiable {
        case clearQuestions, reset, delete
        var id: Self { self }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("Map name", text: $map.name)
                        .submitLabel(.done)
                }

                Section {
                    Picker("Strictness", selection: $map.strictness) {
                        ForEach(Strictness.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("Strictness")
                } footer: {
                    Text(strictnessFooter)
                }

                Section("Syllabus") {
                    Picker("Syllabus", selection: syllabusBinding) {
                        if map.syllabusID == nil { Text("None").tag(String?.none) }
                        ForEach(SyllabusCatalog.all) { Text($0.name).tag(Optional($0.id)) }
                    }
                }

                Section {
                    Toggle("AI suggestions", isOn: $map.aiSuggestionsOn)
                } footer: {
                    Text("Suggests which nodes a question touched.")
                }

                Section("Question history") {
                    if map.questions.isEmpty {
                        Text("No questions yet.")
                            .foregroundStyle(KauriColor.muted)
                    } else {
                        ShareLink(item: QuestionsCSV(map: map),
                                  preview: SharePreview("\(map.name) questions")) {
                            Label("Export", systemImage: "square.and.arrow.up")
                        }
                    }
                    Button("Clear questions", role: .destructive) { confirm = .clearQuestions }
                        .disabled(map.questions.isEmpty)
                }

                layoutSection

                Section {
                    Button("Reset map", role: .destructive) { confirm = .reset }
                        .disabled(map.links.isEmpty)
                } footer: {
                    Text("All links start over. Questions stay.")
                }

                Section {
                    Button("Archive map", action: onArchive)
                    Button("Delete map", role: .destructive) { confirm = .delete }
                } footer: {
                    Text("Archived maps are in Settings, at the bottom of the sidebar.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(KauriColor.background.ignoresSafeArea())
            .navigationTitle("Map settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .confirmationDialog(
                "Switch syllabus?",
                isPresented: Binding(get: { pendingSyllabus != nil }, set: { if !$0 { pendingSyllabus = nil } }),
                titleVisibility: .visible,
                presenting: pendingSyllabus
            ) { syllabus in
                Button("Switch to \(syllabus.name)", role: .destructive) { applySyllabus(syllabus) }
            } message: { _ in
                Text("Your nodes and links start over.")
            }
            .alert(item: $confirm) { which in
                switch which {
                case .clearQuestions:
                    Alert(title: Text("Clear all questions?"), message: Text("This can't be undone."),
                          primaryButton: .destructive(Text("Clear")) { clearQuestions() },
                          secondaryButton: .cancel())
                case .reset:
                    Alert(title: Text("Reset this map?"), message: Text("All links start over."),
                          primaryButton: .destructive(Text("Reset")) { resetLinks() },
                          secondaryButton: .cancel())
                case .delete:
                    Alert(title: Text("Delete \(map.name)?"), message: Text("This can't be undone."),
                          primaryButton: .destructive(Text("Delete")) { onDelete() },
                          secondaryButton: .cancel())
                }
            }
        }
        .tint(KauriColor.primary)
        .onDisappear {
            // Never leave a map without a name.
            if map.modelContext != nil, map.name.trimmingCharacters(in: .whitespaces).isEmpty {
                map.name = "Untitled map"
            }
        }
    }

    /// Only for maps built from a syllabus.
    @ViewBuilder
    private var layoutSection: some View {
        if map.syllabusID != nil {
            Section {
                Button("Reset layout") {
                    withAnimation { _ = SyllabusCatalog.resetLayout(of: map, in: context) }
                }
            } footer: {
                Text("Syllabus nodes go back to their places. Nodes you added stay put.")
            }
        }
    }

    // MARK: Strictness

    private var strictnessFooter: String {
        switch map.strictness {
        case .relaxed:  "Links turn green easily and fade slowly."
        case .standard: "Balanced."
        case .strict:   "Links need more to turn green and fade faster."
        }
    }

    // MARK: Syllabus

    private var syllabusBinding: Binding<String?> {
        Binding(
            get: { map.syllabusID },
            set: { id in
                guard id != map.syllabusID, let syllabus = SyllabusCatalog.syllabus(id: id) else { return }
                if map.nodes.isEmpty {
                    applySyllabus(syllabus)
                } else {
                    pendingSyllabus = syllabus
                }
            }
        )
    }

    private func applySyllabus(_ syllabus: Syllabus) {
        SyllabusCatalog.apply(syllabus, to: map, in: context)
        if map.name.hasPrefix("New map") { map.name = syllabus.name }
        try? context.save()
    }

    // MARK: Actions

    private func clearQuestions() {
        for q in map.questions { context.delete(q) }
        try? context.save()
    }

    private func resetLinks() {
        let now = Date()
        for link in map.links {
            link.engineState = .init(strength: StrengthEngine.newLinkStrength,
                                     stability: StrengthEngine.defaultStability, lastUpdated: now)
        }
        try? context.save()
    }
}

/// The map's questions as a CSV file, built only when the share sheet asks for it.
struct QuestionsCSV: Transferable {
    let name: String
    let csv: String

    @MainActor
    init(map: StudyMap) {
        name = map.name.replacingOccurrences(of: "/", with: "-")
        let rows = map.questions.sorted { $0.createdAt < $1.createdAt }.map { q in
            [
                q.createdAt.formatted(.iso8601),
                q.rating?.title ?? "Saved for later",
                q.nodes.map(\.title).sorted().joined(separator: "; "),
                q.text,
            ].map(Self.field).joined(separator: ",")
        }
        csv = (["Date,Result,Concepts,Question"] + rows).joined(separator: "\n")
    }

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .commaSeparatedText) { file in
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(file.name) questions.csv")
            try file.csv.write(to: url, atomically: true, encoding: .utf8)
            return SentTransferredFile(url)
        }
    }

    private static func field(_ s: String) -> String {
        "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}

#Preview {
    let container = ModelContainer.preview
    let map = try! container.mainContext.fetch(FetchDescriptor<StudyMap>()).first!
    return MapSettingsView(map: map).modelContainer(container)
}
