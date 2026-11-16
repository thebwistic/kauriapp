import SwiftUI
import SwiftData

/// Every question logged on a map, or only those that touched one node.
/// Saved-for-later ones can be rated from here.
struct QuestionArchiveView: View {
    let map: StudyMap
    /// Show only this node's questions (from the node card).
    var node: Node? = nil
    /// Called with a saved-for-later question the student wants to rate now.
    let onRate: (LoggedQuestion) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    private var questions: [LoggedQuestion] {
        map.questions
            .filter { q in
                guard !q.isDeleted else { return false }
                guard let node else { return true }
                return q.nodes.contains { $0.persistentModelID == node.persistentModelID }
            }
            .sorted { $0.createdAt > $1.createdAt }
    }

    var body: some View {
        NavigationStack {
            Group {
                if questions.isEmpty {
                    ContentUnavailableView {
                        Label("No questions yet", systemImage: "camera")
                    } description: {
                        Text(node == nil ? "Snap one from the map." : "None touch this node yet.")
                    }
                } else {
                    list
                }
            }
            .background(KauriColor.background.ignoresSafeArea())
            .navigationTitle(node.map { "\($0.title)" } ?? "Questions")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .tint(KauriColor.primary)
    }

    private var list: some View {
        let saved = questions.filter { $0.rating == nil }
        let done = questions.filter { $0.rating != nil }
        return List {
            if !saved.isEmpty {
                Section("Saved for later") {
                    ForEach(saved) { q in
                        Button { onRate(q) } label: {
                            QuestionRow(question: q, trailing: "Rate")
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Opens it to rate.")
                    }
                    .onDelete { delete(saved, at: $0) }
                }
            }
            if !done.isEmpty {
                Section("Rated") {
                    ForEach(done) { QuestionRow(question: $0) }
                        .onDelete { delete(done, at: $0) }
                }
            }
        }
        .scrollContentBackground(.hidden)
    }

    private func delete(_ items: [LoggedQuestion], at offsets: IndexSet) {
        for i in offsets { context.delete(items[i]) }
        try? context.save()
    }
}

private struct QuestionRow: View {
    let question: LoggedQuestion
    var trailing: String?

    var body: some View {
        HStack(spacing: 12) {
            thumbnail
            VStack(alignment: .leading, spacing: 4) {
                Text(question.text.isEmpty ? "Question" : question.text)
                    .kauriFont(.body)
                    .foregroundStyle(KauriColor.ink)
                    .lineLimit(2)
                HStack(spacing: 6) {
                    if let rating = question.rating {
                        Circle().fill(rating.color).frame(width: 8, height: 8)
                        Text(rating.title)
                    }
                    Text(question.createdAt, format: .relative(presentation: .named))
                    if !question.nodes.isEmpty {
                        Text("· " + question.nodes.map(\.title).sorted().joined(separator: ", "))
                            .lineLimit(1)
                    }
                }
                .kauriFont(.caption)
                .foregroundStyle(KauriColor.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let trailing {
                Text(trailing)
                    .kauriFont(.action)
                    .foregroundStyle(KauriColor.primary)
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var thumbnail: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        Group {
            if let data = question.imageData, let image = UIImage(data: data) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                KauriColor.thumbnail
            }
        }
        .frame(width: 56, height: 56)
        .clipShape(shape)
        .accessibilityHidden(true)
    }
}

#Preview {
    let container = ModelContainer.preview
    let map = try! container.mainContext.fetch(FetchDescriptor<StudyMap>()).first!
    let q1 = LoggedQuestion(text: MockQuestionAnalyzer.canned[0].text, nodes: Array(map.nodes.prefix(2)), rating: .gotThere)
    let q2 = LoggedQuestion(text: MockQuestionAnalyzer.canned[2].text)
    map.questions.append(contentsOf: [q1, q2])
    return QuestionArchiveView(map: map) { _ in }
        .modelContainer(container)
}
