import SwiftUI

/// Small floating card for naming a node: adding a new one or renaming.
/// Guards against duplicates while you type:
/// - same concept already on the map ("Newton's second law" = "Newton's 2nd law")
///   → it offers that node; a new one can't be made;
/// - a typo apart ("Fricton") → "Use Friction" is the main button, "Add anyway" is small;
/// - related ("Frictional force") → "Did you mean Friction?" suggestions.
struct ConceptEditorCard: View {
    enum Purpose: Equatable {
        case add
        case rename(current: String)
    }

    let purpose: Purpose
    /// Names already on the map (for rename: without the node being renamed).
    let existingTitles: [String]
    /// A new, non-duplicate name was confirmed.
    let onSubmit: (String) -> Void
    /// The student chose an existing node instead.
    let onPickExisting: (String) -> Void
    let onClose: () -> Void

    @State private var text = ""
    @FocusState private var focused: Bool

    private var isAdd: Bool { purpose == .add }
    private var cleaned: String { ConceptMatcher.cleanTitle(text) }
    private var matches: [ConceptMatcher.Match] { ConceptMatcher.matches(for: cleaned, in: existingTitles) }
    private var same: String? { matches.first { $0.strength == .same }?.title }
    private var strong: String? { same == nil ? matches.first { $0.strength == .strong }?.title : nil }
    private var related: [String] {
        matches.filter { $0.strength == .related || ($0.strength == .strong && $0.title != strong) }.map(\.title)
    }
    private var unchanged: Bool {
        if case .rename(let current) = purpose { return cleaned == current }
        return false
    }
    private var canCreate: Bool { !cleaned.isEmpty && same == nil && !unchanged }

    var body: some View {
        KauriCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(isAdd ? "New node" : "Rename node")
                        .kauriFont(.cardTitle)
                        .foregroundStyle(KauriColor.ink)
                    Spacer()
                    KauriCloseButton(action: onClose)
                }
                .frame(height: 32)

                HStack(spacing: 10) {
                    field
                    if strong == nil {
                        Button(isAdd ? (same != nil ? "Use" : "Add") : "Save", action: submit)
                            .buttonStyle(.kauriPrimary)
                            .disabled(!canCreate && !(isAdd && same != nil))
                            .opacity(canCreate || (isAdd && same != nil) ? 1 : 0.45)
                    }
                }

                if let same {
                    if isAdd {
                        matchRow(prefix: "Already on the map:", title: same)
                    } else {
                        Text("\(same) is already on the map.")
                            .kauriFont(.caption)
                            .foregroundStyle(KauriColor.muted)
                    }
                } else if let strong {
                    strongChoice(strong)
                }

                if same == nil, !related.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(related, id: \.self) { title in
                            if isAdd {
                                matchRow(prefix: "Did you mean", title: title, suffix: "?")
                            } else {
                                Text("Close to \(title).")
                                    .kauriFont(.caption)
                                    .foregroundStyle(KauriColor.muted)
                            }
                        }
                    }
                }
            }
        }
        .onAppear {
            if case .rename(let current) = purpose { text = current }
            focused = true
        }
    }

    private var field: some View {
        TextField("Name", text: $text)
            .kauriFont(.body)
            .focused($focused)
            .submitLabel(.done)
            .autocorrectionDisabled()
            .textInputAutocapitalization(.sentences)
            .onSubmit(submit)
            .padding(.horizontal, 14)
            .frame(minHeight: KauriMetrics.minTap)
            .background(KauriColor.surfaceSunk,
                        in: RoundedRectangle(cornerRadius: KauriMetrics.buttonRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: KauriMetrics.buttonRadius, style: .continuous)
                    .strokeBorder(KauriColor.hairlineSoft, lineWidth: 1)
            )
    }

    /// A near-certain duplicate: using the existing node is the main action.
    @ViewBuilder
    private func strongChoice(_ title: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Looks like \(title).")
                .kauriFont(.caption)
                .foregroundStyle(KauriColor.muted)
            HStack(spacing: 10) {
                if isAdd {
                    Button("Use \(title)") { onPickExisting(title) }
                        .buttonStyle(.kauriPrimary)
                        .lineLimit(1)
                }
                Button(isAdd ? "Add anyway" : "Save anyway") { if canCreate { onSubmit(cleaned) } }
                    .buttonStyle(KauriTextButtonStyle(color: KauriColor.muted))
                    .disabled(!canCreate)
                Spacer(minLength: 0)
            }
        }
    }

    /// "Did you mean **Friction**?" — tap to use the existing node.
    private func matchRow(prefix: String, title: String, suffix: String = "") -> some View {
        Button { onPickExisting(title) } label: {
            HStack(spacing: 4) {
                Text(prefix).foregroundStyle(KauriColor.muted)
                Text(title + suffix).fontWeight(.semibold).foregroundStyle(KauriColor.primary)
                Spacer(minLength: 0)
            }
            .kauriFont(.caption)
            .frame(minHeight: 36)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(prefix) \(title). Use it.")
    }

    /// Return key / main button. Never creates a duplicate; a strong match needs "Add anyway".
    private func submit() {
        if let same, isAdd {
            onPickExisting(same)
        } else if let strong, isAdd {
            onPickExisting(strong)
        } else if canCreate, strong == nil {
            onSubmit(cleaned)
        }
    }
}

#Preview {
    ConceptEditorCard(purpose: .add, existingTitles: ["Friction", "Normal force"],
                      onSubmit: { _ in }, onPickExisting: { _ in }, onClose: {})
        .frame(width: 420)
        .padding(40)
        .background(KauriColor.background)
}
