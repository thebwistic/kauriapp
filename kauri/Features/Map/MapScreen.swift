import SwiftUI
import SwiftData
import PhotosUI

/// One map: canvas, toolbar (with "+" to add a node), camera button, and the
/// floating cards (capture, the card next to a tapped node, naming a node).
struct MapScreen: View {
    let map: StudyMap
    /// Whether the info-card walkthrough is showing.
    @Binding var showTips: Bool
    var onOpenSettings: () -> Void = {}

    @Environment(\.modelContext) private var context
    @Environment(\.questionAnalyzer) private var analyzer
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // Capture
    @State private var draft: CaptureDraft?
    @State private var showCamera = false
    @State private var showLibrary = false
    @State private var libraryItem: PhotosPickerItem?
    @State private var showArchive = false

    // Editing dots
    /// The dot whose card is open.
    @State private var editingNode: PersistentIdentifier?
    /// Set while choosing the dot to merge `editingNode` into.
    @State private var isMerging = false
    @State private var editor: EditorRequest?
    @State private var confirm: Confirm?

    // Map feedback
    @State private var popping: Set<PersistentIdentifier> = []
    @State private var linksVersion = 0
    /// Measured height of the capture card, so the map makes exactly enough room.
    @State private var cardHeight: CGFloat = 250
    /// Measured size of the node card, for placing it next to its node.
    @State private var nodeCardSize = CGSize(width: NodeCard.width, height: 170)
    /// Bumped to zoom the map back out (e.g. when tips start, so targets are visible).
    @State private var zoomReset = 0

    /// What the name card is for.
    private enum EditorRequest: Hashable {
        case add(x: Double?, y: Double?)   // nil = pick a spot
        case addForQuestion
        case rename(PersistentIdentifier)

        static func add(at point: CGPoint?) -> EditorRequest {
            .add(x: point.map { Double($0.x) }, y: point.map { Double($0.y) })
        }
    }

    private enum Confirm: Identifiable {
        case delete(PersistentIdentifier)
        case merge(from: PersistentIdentifier, into: PersistentIdentifier)
        var id: String {
            switch self {
            case .delete(let id): "delete-\(id.hashValue)"
            case .merge(let a, let b): "merge-\(a.hashValue)-\(b.hashValue)"
            }
        }
    }

    var body: some View {
        if map.modelContext == nil || map.isDeleted {
            // Deleted map on its way out: draw nothing that reads it.
            KauriColor.background.ignoresSafeArea()
        } else {
            screen
        }
    }

    private func node(_ id: PersistentIdentifier?) -> Node? {
        guard let id else { return nil }
        return map.nodes.first { $0.persistentModelID == id && !$0.isDeleted }
    }


    private var screen: some View {
        GeometryReader { proxy in
            MapCanvasView(
                map: map,
                insets: EdgeInsets(top: 0, leading: 0, bottom: draft != nil ? cardHeight + 24 : 0, trailing: 0),
                selection: draft?.selected ?? node(editingNode).map { [$0.persistentModelID] },
                dimOthers: draft != nil,
                focusedNode: draft == nil ? node(editingNode)?.persistentModelID : nil,
                onTapNode: tap,
                onMoveNode: draft == nil ? { node, position in NodeEditor.move(node, to: position, in: context) } : nil,
                onLongPressEmpty: (draft == nil && editor == nil && !isMerging) ? { position in
                    editingNode = nil
                    editor = .add(at: position)
                } : nil,
                onTapEmpty: { if draft == nil, !isMerging { editingNode = nil } },
                popping: popping,
                linksVersion: linksVersion,
                resetSignal: zoomReset
            )
            .overlay { emptyHint }
            .overlay(alignment: .bottom) { bottomArea(width: proxy.size.width) }
            .overlayPreferenceValue(NodeAnchorKey.self) { anchors in nodeCallout(anchors) }
            .overlay(alignment: .top) { editorCard(width: proxy.size.width) }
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
        .animation(reduceMotion ? .default : .spring(duration: 0.35, bounce: 0.15), value: editingNode)
        .animation(reduceMotion ? .default : .spring(duration: 0.3, bounce: 0.1), value: editor)
        .animation(reduceMotion ? .default : .smooth(duration: 0.25), value: isMerging)
        .mapToolbar(title: map.name,
                    onAddNode: { draft = nil; editingNode = nil; isMerging = false; editor = .add(at: nil) },
                    onTips: { closeEverything(); withAnimation { showTips.toggle() } },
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
                closeEverything()
                draft = CaptureDraft(question: question)
            }
        }
        .alert(item: $confirm, content: confirmAlert)
    }

    // MARK: Bottom: capture card, or the camera button

    @ViewBuilder
    private func bottomArea(width: CGFloat) -> some View {
        if let draft {
            CaptureCard(
                draft: draft,
                selectedTitles: selectedTitles(draft),
                onSaveForLater: { finish(draft, rating: nil) },
                onAddDot: { editor = .addForQuestion },
                onClose: { self.draft = nil; editor = nil },
                onRate: { finish(draft, rating: $0) }
            )
            .frame(width: KauriMetrics.floatingCardWidth(available: width))
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { cardHeight = $0 }
            .padding(.bottom, 24)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        } else {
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

    // MARK: The card next to a tapped node

    @ViewBuilder
    private func nodeCallout(_ anchors: [PersistentIdentifier: Anchor<CGRect>]) -> some View {
        if draft == nil, let node = node(editingNode), let anchor = anchors[node.persistentModelID] {
            GeometryReader { proxy in
                // Keep clear of the node's own label (under the dot) on every side,
                // while the pointer still aims at the dot's middle.
                let target = proxy[anchor].insetBy(dx: -64, dy: -38)
                let bounds = CGRect(origin: .zero, size: proxy.size)
                    .inset(by: UIEdgeInsets(top: 0, left: 0, bottom: 130, right: 0))   // keep clear of the camera
                // Beside the node first (covers least of the map), then above/below.
                let sides: [TipsOverlay.Side] = target.midX < bounds.midX
                    ? [.right, .left, .above, .below] : [.left, .right, .above, .below]
                let placement = TipsOverlay.place(card: nodeCardSize, near: target, preferred: .right,
                                                  in: bounds, order: sides)
                NodeCard(
                    title: node.title,
                    detail: detail(for: node),
                    isMerging: isMerging,
                    canMerge: map.nodes.count > 1,
                    notch: placement.notch,
                    onRename: { editor = .rename(node.persistentModelID) },
                    onMerge: { editor = nil; isMerging = true },
                    onCancelMerge: { isMerging = false },
                    onDelete: { confirm = .delete(node.persistentModelID) },
                    onClose: { editingNode = nil; isMerging = false; editor = nil }
                )
                .onGeometryChange(for: CGSize.self) { $0.size } action: { nodeCardSize = $0 }
                .offset(x: placement.origin.x, y: placement.origin.y)
                .transition(.scale(scale: 0.92).combined(with: .opacity))
                .id(node.persistentModelID)
            }
        }
    }

    private func detail(for node: Node) -> String {
        let links = node.links.count, questions = node.questions.count
        let threshold = StrengthEngine.greenThreshold(map.strictness)
        let state = links == 0 ? "No links yet" : (node.readiness(now: .now) >= threshold ? "Strong" : "Fading")
        return "\(state) · \(links) \(links == 1 ? "link" : "links") · \(questions) \(questions == 1 ? "question" : "questions")"
    }

    // MARK: Top: the name card

    @ViewBuilder
    private func editorCard(width: CGFloat) -> some View {
        if let editor {
            let renaming: Node? = { if case .rename(let id) = editor { return node(id) } else { return nil } }()
            ConceptEditorCard(
                purpose: renaming.map { .rename(current: $0.title) } ?? .add,
                existingTitles: map.nodes
                    .filter { $0.persistentModelID != renaming?.persistentModelID }
                    .map(\.title),
                onSubmit: { submit($0, for: editor) },
                onPickExisting: { pickExisting($0, for: editor) },
                onClose: { self.editor = nil }
            )
            .frame(width: min(420, max(0, width - 32)))
            .padding(.top, 12)
            .transition(.move(edge: .top).combined(with: .opacity))
            .id(editor)
        }
    }

    private func submit(_ name: String, for request: EditorRequest) {
        editor = nil
        switch request {
        case .add(let x, let y):
            let position: CGPoint? = (x != nil && y != nil) ? CGPoint(x: x!, y: y!) : nil
            if case .created(let node) = NodeEditor.add(title: name, at: position, to: map, in: context) {
                pop([node])
            }
        case .addForQuestion:
            guard let draft else { return }
            let anchors = map.nodes.filter { draft.selected.contains($0.persistentModelID) }
            switch NodeEditor.add(title: name, near: anchors, to: map, in: context) {
            case .created(let node), .existing(let node):
                draft.selected.insert(node.persistentModelID)
            case .invalid:
                break
            }
        case .rename(let id):
            if let node = node(id) { NodeEditor.rename(node, to: name, in: context) }
        }
    }

    /// The student chose an existing dot from the "did you mean" list.
    private func pickExisting(_ title: String, for request: EditorRequest) {
        editor = nil
        guard let existing = map.nodes.first(where: { $0.title == title }) else { return }
        switch request {
        case .addForQuestion:
            draft?.selected.insert(existing.persistentModelID)
        case .add, .rename:
            pop([existing])   // "it's here"
        }
    }

    // MARK: Tapping dots

    private func tap(_ node: Node) {
        let id = node.persistentModelID
        if let draft {
            draft.toggle(id)
        } else if isMerging, let source = editingNode {
            if id != source { confirm = .merge(from: source, into: id) }
        } else {
            editor = nil
            editingNode = (editingNode == id) ? nil : id
        }
    }

    private func confirmAlert(_ which: Confirm) -> Alert {
        switch which {
        case .delete(let id):
            let name = node(id)?.title ?? "this node"
            return Alert(title: Text("Delete \(name)?"),
                         message: Text("Its links go too. Questions stay."),
                         primaryButton: .destructive(Text("Delete")) { delete(id) },
                         secondaryButton: .cancel())
        case .merge(let from, let into):
            let a = node(from)?.title ?? "this node", b = node(into)?.title ?? "that node"
            return Alert(title: Text("Merge \(a) into \(b)?"),
                         message: Text("\(a)'s links and questions move to \(b)."),
                         primaryButton: .default(Text("Merge")) { merge(from, into) },
                         secondaryButton: .cancel())
        }
    }

    private func delete(_ id: PersistentIdentifier) {
        editingNode = nil
        isMerging = false
        editor = nil
        guard let node = node(id) else { return }
        NodeEditor.delete(node, in: context)
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.4)) { linksVersion += 1 }
    }

    private func merge(_ from: PersistentIdentifier, _ into: PersistentIdentifier) {
        isMerging = false
        guard let source = node(from), let target = node(into) else { editingNode = nil; return }
        editingNode = into
        NodeEditor.merge(source, into: target, in: context)
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.4)) { linksVersion += 1 }
        pop([target])
    }

    private func closeEverything() {
        draft = nil
        editingNode = nil
        isMerging = false
        editor = nil
    }

    /// Briefly enlarges dots (after a rating, or to say "here it is").
    private func pop(_ nodes: [Node]) {
        popping = Set(nodes.map(\.persistentModelID))
        Task {
            try? await Task.sleep(for: .milliseconds(350))
            popping = []
        }
    }

    // MARK: Empty map

    @ViewBuilder
    private var emptyHint: some View {
        if map.nodes.isEmpty, draft == nil, editor == nil {
            VStack(spacing: 12) {
                Text("Add your first node, or snap a question.")
                    .kauriFont(.body)
                    .foregroundStyle(KauriColor.muted)
                    .multilineTextAlignment(.center)
                Button("Add a node") { editor = .add(at: nil) }
                    .buttonStyle(.kauriPrimary)
                Menu {
                    ForEach(SyllabusCatalog.all) { syllabus in
                        Button(syllabus.name) { start(from: syllabus) }
                    }
                } label: {
                    Text("Start from a syllabus")
                        .kauriFont(.action)
                        .foregroundStyle(KauriColor.primary)
                        .frame(minHeight: KauriMetrics.minTap)
                }
            }
            .padding(.horizontal, 24)
        }
    }

    private func start(from syllabus: Syllabus) {
        SyllabusCatalog.apply(syllabus, to: map, in: context)
        if map.name.hasPrefix("New map") { map.name = syllabus.name }
        try? context.save()
    }

    // MARK: Capture

    private func capture() {
        if PhotoSource.cameraAvailable { showCamera = true } else { showLibrary = true }
    }

    private func start(with imageData: Data?) {
        guard let imageData else { return }
        closeEverything()
        let draft = CaptureDraft(imageData: imageData, isAnalyzing: true)
        self.draft = draft
        let concepts = map.nodes.sorted { $0.displayImportance > $1.displayImportance }.map(\.title)
        let suggest = map.aiSuggestionsOn
        Task {
            let result = (try? await analyzer.analyze(imageData: imageData, concepts: concepts, suggestConcepts: suggest))
                ?? QuestionAnalysis(text: "Question from your photo.", conceptTitles: [])
            // The card may have been closed, or the map deleted, while we waited.
            guard self.draft === draft, map.modelContext != nil else { return }
            let ids = Set(map.nodes.filter { result.conceptTitles.contains($0.title) }.map(\.persistentModelID))
            draft.text = result.text
            // Keep anything the student already picked while we were thinking.
            draft.selected.formUnion(ids)
            draft.suggested = ids
            draft.isAnalyzing = false
        }
    }

    private func selectedTitles(_ draft: CaptureDraft) -> [String] {
        map.nodes
            .filter { draft.selected.contains($0.persistentModelID) }
            .sorted { $0.displayImportance != $1.displayImportance
                ? $0.displayImportance > $1.displayImportance : $0.title < $1.title }
            .map(\.title)
    }

    private func finish(_ draft: CaptureDraft, rating: Rating?) {
        let nodes = map.nodes.filter { draft.selected.contains($0.persistentModelID) }
        let touched = QuestionLogger.save(
            existing: draft.existing, imageData: draft.imageData, text: draft.text,
            nodes: nodes, rating: rating, map: map, context: context
        )
        try? context.save()
        self.draft = nil
        editor = nil
        guard !touched.isEmpty else { return }

        // Links cross-fade to their new colours; the rated dots pop.
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.6)) { linksVersion += 1 }
        pop(touched)
    }
}
