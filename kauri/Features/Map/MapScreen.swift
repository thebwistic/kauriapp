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
    /// Measured height of the capture card, so the map makes exactly enough room.
    @State private var cardHeight: CGFloat = 250
    /// Bumped to zoom the map back out (e.g. when tips start, so targets are visible).
    @State private var zoomReset = 0

    var body: some View {
        if map.modelContext == nil || map.isDeleted {
            // Deleted map on its way out: draw nothing that reads it.
            KauriColor.background.ignoresSafeArea()
        } else {
            screen
        }
    }

    private var screen: some View {
        GeometryReader { proxy in
            MapCanvasView(
                map: map,
                insets: EdgeInsets(top: 0, leading: 0, bottom: draft == nil ? 0 : cardHeight + 24, trailing: 0),
                selection: draft?.selected,
                onTapNode: { node in draft?.toggle(node.persistentModelID) },
                popping: popping,
                linksVersion: linksVersion,
                resetSignal: zoomReset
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
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { cardHeight = $0 }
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
        // During the walkthrough the map is look-only; sidebar and toolbar still work.
        .allowsHitTesting(!showTips)
        .overlayPreferenceValue(TipTargetKey.self) { anchors in
            if showTips {
                GeometryReader { outer in
                    // Visible part = this view's safe area (not under sidebar or bars).
                    let safe = outer.safeAreaInsets
                    let visible = CGRect(x: safe.leading, y: safe.top,
                                         width: outer.size.width, height: outer.size.height)
                    GeometryReader { proxy in
                        TipsOverlay(targets: anchors.mapValues { proxy[$0] }, visible: visible) {
                            withAnimation { showTips = false }
                        }
                    }
                    .ignoresSafeArea()
                }
            }
        }
        .animation(reduceMotion ? .default : .spring(duration: 0.4, bounce: 0.15), value: draft?.id)
        .mapToolbar(title: map.name,
                    onTips: { draft = nil; withAnimation { showTips.toggle() } },
                    onHistory: { showArchive = true },
                    onSettings: onOpenSettings)
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { image in start(with: PhotoSource.jpeg(from: image)) }
                .ignoresSafeArea()
        }
        .onChange(of: showTips) { _, showing in if showing { zoomReset += 1 } }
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
            // The card may have been closed, or the map deleted, while we waited.
            guard self.draft === draft, map.modelContext != nil else { return }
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
