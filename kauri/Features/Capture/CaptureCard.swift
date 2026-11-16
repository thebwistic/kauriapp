import SwiftUI
import SwiftData

/// A question being captured or rated. Lives only while the card is open.
@Observable
final class CaptureDraft: Identifiable {
    let id = UUID()
    var imageData: Data?
    var text: String
    var selected: Set<PersistentIdentifier>
    var suggested: Set<PersistentIdentifier> = []
    var isAnalyzing: Bool
    /// Set when rating a question that was saved for later.
    var existing: LoggedQuestion?

    init(imageData: Data?, text: String = "", selected: Set<PersistentIdentifier> = [],
         isAnalyzing: Bool = false, existing: LoggedQuestion? = nil) {
        self.imageData = imageData
        self.text = text
        self.selected = selected
        self.isAnalyzing = isAnalyzing
        self.existing = existing
    }

    convenience init(question: LoggedQuestion) {
        self.init(imageData: question.imageData, text: question.text,
                  selected: Set(question.nodes.map(\.persistentModelID)), existing: question)
    }

    func toggle(_ id: PersistentIdentifier) {
        if selected.contains(id) { selected.remove(id) } else { selected.insert(id) }
    }
}

/// After-photo card, floating over the bottom of the map (iPad-Capture.dc.html).
struct CaptureCard: View {
    let draft: CaptureDraft
    /// Selected concepts, in map order, for the caption.
    let selectedTitles: [String]
    let onSaveForLater: () -> Void
    /// Type a new node for this question (it's added to the map and selected).
    var onAddDot: () -> Void = {}
    let onClose: () -> Void
    let onRate: (Rating) -> Void

    var body: some View {
        KauriCard {
            VStack(alignment: .leading, spacing: 12) {
                header
                HStack(alignment: .center, spacing: 16) {
                    thumbnail
                    VStack(alignment: .leading, spacing: 10) {
                        questionText
                        caption
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                KauriRatingRow(onRate: onRate)
                    .disabled(!canRate)
                    .opacity(canRate ? 1 : 0.45)
            }
        }
    }

    private var canRate: Bool { !draft.isAnalyzing && !draft.selected.isEmpty }

    private var header: some View {
        HStack(spacing: 4) {
            Label(draft.existing == nil ? "New question" : "Saved question", systemImage: "viewfinder")
                .labelStyle(CardTitleLabelStyle())
            Spacer(minLength: 8)
            if draft.existing == nil {
                Button("Save for later", action: onSaveForLater)
                    .buttonStyle(.kauriText)
                    .disabled(draft.isAnalyzing)
            }
            KauriCloseButton(action: onClose)
        }
        .frame(height: 32)
    }

    @ViewBuilder
    private var thumbnail: some View {
        let shape = RoundedRectangle(cornerRadius: KauriMetrics.largeButtonRadius, style: .continuous)
        Group {
            if let data = draft.imageData, let image = UIImage(data: data) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                KauriColor.thumbnail.overlay {
                    Image(systemName: "photo").foregroundStyle(KauriColor.muted)
                }
            }
        }
        .frame(width: KauriMetrics.thumbnail, height: KauriMetrics.thumbnail)
        .clipShape(shape)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var questionText: some View {
        if draft.isAnalyzing {
            HStack(spacing: 8) {
                ProgressView()
                Text("Finding the nodes…")
                    .kauriFont(.body)
                    .foregroundStyle(KauriColor.muted)
            }
        } else {
            Text(draft.text)
                .kauriFont(.body)
                .foregroundStyle(KauriColor.ink)
                .lineSpacing(3)
                .lineLimit(4)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private var caption: some View {
        if !draft.isAnalyzing {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                if !draft.suggested.isEmpty {
                    Image(systemName: "sparkle")
                        .font(.system(size: 11))
                        .foregroundStyle(KauriColor.amber)
                        .accessibilityHidden(true)
                }
                Text(captionText)
                    .kauriFont(.caption)
                    .foregroundStyle(KauriColor.muted)
                Spacer(minLength: 8)
                Button(action: onAddDot) {
                    Label("Add node", systemImage: "plus")
                        .labelStyle(.titleAndIcon)
                        .kauriFont(.caption)
                        .fontWeight(.semibold)
                        .foregroundStyle(KauriColor.primary)
                        .padding(.horizontal, 10)
                        .frame(height: 30)
                        .background(KauriColor.selectedRow, in: Capsule())
                        .contentShape(Rectangle().inset(by: -7))   // 44pt tap area
                }
                .buttonStyle(.plain)
                .fixedSize()
                .accessibilityLabel("Add a new node for this question")
            }
        }
    }

    private var captionText: String {
        selectedTitles.isEmpty
            ? "Tap nodes on the map, or add one"
            : selectedTitles.joined(separator: ", ") + " · tap the map to change"
    }
}

private struct CardTitleLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 8) {
            configuration.icon
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(KauriColor.muted)
            configuration.title
                .kauriFont(.cardTitle)
                .foregroundStyle(KauriColor.ink)
        }
    }
}

#Preview {
    CaptureCard(
        draft: CaptureDraft(imageData: nil, text: MockQuestionAnalyzer.canned[0].text),
        selectedTitles: ["Friction", "Inclined plane", "Normal force"],
        onSaveForLater: {}, onClose: {}, onRate: { _ in }
    )
    .frame(width: 620)
    .padding(40)
    .background(KauriColor.background)
}
