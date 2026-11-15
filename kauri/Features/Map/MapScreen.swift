import SwiftUI
import SwiftData
import PhotosUI

/// One map: canvas, toolbar, camera button, and the capture card when a photo is taken.
struct MapScreen: View {
    let map: StudyMap
    /// Whether the info-card walkthrough is showing.
    @Binding var showTips: Bool
    var onOpenSettings: () -> Void = {}

    @Environment(\.modelContext) private var context
    @Environment(\.questionAnalyzer) private var analyzer
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var draft: CaptureDraft?
    @State private var showCamera = false
    @State private var showLibrary = false
    @State private var libraryItem: PhotosPickerItem?
    @State private var showArchive = false
    @State private var popping: Set<PersistentIdentifier> = []
    @State private var linksVersion = 0

    var body: some View {
        GeometryReader { proxy in
            MapCanvasView(
                map: map,
                insets: EdgeInsets(top: 0, leading: 0, bottom: draft == nil ? 0 : 250, trailing: 0),
                selection: draft?.selected,
                onTapNode: { node in draft?.toggle(node.persistentModelID) },
                popping: popping,
                linksVersion: linksVersion
            )
            .overlay { emptyHint }
            .overlay(alignment: .bottom) {
                if let draft {
                    CaptureCard(
                        draft: draft,
                        selectedTitles: selectedTitles(draft),
                        onSaveForLater: { finish(draft, rating: nil) },
                        onClose: { close() },
                        onRate: { finish(draft, rating: $0) }
                    )
                    .frame(width: KauriMetrics.floatingCardWidth(available: proxy.size.width))
                    .padding(.bottom, 24)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                } else if !map.nodes.isEmpty {
                    KauriCameraButton(action: capture)
                        .contextMenu {
                            if PhotoSource.cameraAvailable {
                                Button("Take photo", systemImage: "camera") { showCamera = true }
                            }
                            Button("Choose photo", systemImage: "photo.on.rectangle") { showLibrary = true }
                        }
                        .tipTarget(.camera)
                        .padding(.bottom, 24)
                        .transition(.scale.combined(with: .opacity))
                }
            }
        }
        .overlayPreferenceValue(TipTargetKey.self) { anchors in
            if showTips {
                GeometryReader { proxy in
                    TipsOverlay(targets: anchors.mapValues { proxy[$0] }) {
                        withAnimation { showTips = false }
                    }
                }
                .ignoresSafeArea()
            }
        }
        .animation(reduceMotion ? .default : .spring(duration: 0.4, bounce: 0.15), value: draft?.id)
        .mapToolbar(title: map.name,
                    onTips: { draft = nil; withAnimation { showTips = true } },
                    onArchive: { showArchive = true })
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { image in start(with: PhotoSource.jpeg(from: image)) }
                .ignoresSafeArea()
        }
        .photosPicker(isPresented: $showLibrary, selection: $libraryItem, matching: .images)
        .onChange(of: libraryItem) { _, item in
            guard let item else { return }
            libraryItem = nil
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    start(with: PhotoSource.jpeg(from: image))
                }
            }
        }
        .sheet(isPresented: $showArchive) {
            QuestionArchiveView(map: map) { question in
                showArchive = false
                draft = CaptureDraft(question: question)
            }
        }
        .onChange(of: map.persistentModelID) { _, _ in draft = nil }
    }

    // MARK: Empty map

    @ViewBuilder
    private var emptyHint: some View {
        if map.nodes.isEmpty {
            VStack(spacing: 12) {
                Text("Pick a syllabus to start.")
                    .kauriFont(.body)
                    .foregroundStyle(KauriColor.muted)
                Button("Choose syllabus", action: onOpenSettings)
                    .buttonStyle(.kauriPrimary)
            }
        }
    }

    // MARK: Capture

    private func capture() {
        if PhotoSource.cameraAvailable { showCamera = true } else { showLibrary = true }
    }

    private func start(with imageData: Data?) {
        guard let imageData else { return }
        let draft = CaptureDraft(imageData: imageData, isAnalyzing: true)
        self.draft = draft
        let concepts = map.nodes.sorted { $0.importance > $1.importance }.map(\.title)
        let suggest = map.aiSuggestionsOn
        Task {
            let result = (try? await analyzer.analyze(imageData: imageData, concepts: concepts, suggestConcepts: suggest))
                ?? QuestionAnalysis(text: "Question from your photo.", conceptTitles: [])
            let ids = Set(map.nodes.filter { result.conceptTitles.contains($0.title) }.map(\.persistentModelID))
            draft.text = result.text
            draft.selected = ids
            draft.suggested = ids
            draft.isAnalyzing = false
        }
    }

    private func selectedTitles(_ draft: CaptureDraft) -> [String] {
        map.nodes
            .filter { draft.selected.contains($0.persistentModelID) }
            .sorted { $0.importance > $1.importance }
            .map(\.title)
    }

    private func finish(_ draft: CaptureDraft, rating: Rating?) {
        let nodes = map.nodes.filter { draft.selected.contains($0.persistentModelID) }
        let touched = QuestionLogger.save(
            existing: draft.existing, imageData: draft.imageData, text: draft.text,
            nodes: nodes, rating: rating, map: map, context: context
        )
        try? context.save()
        close()
        guard !touched.isEmpty else { return }

        // Links cross-fade to their new colours; the rated dots pop.
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.6)) { linksVersion += 1 }
        popping = Set(touched.map(\.persistentModelID))
        Task {
            try? await Task.sleep(for: .milliseconds(350))
            popping = []
        }
    }

    private func close() {
        draft = nil
    }
}
