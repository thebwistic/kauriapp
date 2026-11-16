import SwiftUI

/// Small floating card for naming a dot: adding a new one or renaming.
/// Shows close matches while you type, so duplicates don't creep in
/// ("Frictional force" → did you mean Friction?).
struct ConceptEditorCard: View {
    enum Purpose: Equatable {
        case add
        case rename(current: String)
    }

    let purpose: Purpose
    /// Names already on the map (for rename: without the dot being renamed).
    let existingTitles: [String]
    /// A new, non-duplicate name was confirmed.
    let onSubmit: (String) -> Void
    /// The student chose an existing dot instead.
    let onPickExisting: (String) -> Void
    let onClose: () -> Void

    @State private var text = ""
    @FocusState private var focused: Bool

    private var cleaned: String { ConceptMatcher.cleanTitle(text) }
    private var exact: String? { ConceptMatcher.exactMatch(for: cleaned, in: existingTitles) }
    private var suggestions: [String] {
        ConceptMatcher.matches(for: cleaned, in: existingTitles).filter { $0 != exact }
    }
    private var unchanged: Bool {
        if case .rename(let current) = purpose { return cleaned == current }
        return false
    }
    private var canSubmit: Bool { !cleaned.isEmpty && exact == nil && !unchanged }

    var body: some View {
        KauriCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(purpose == .add ? "New dot" : "Rename dot")
                        .kauriFont(.cardTitle)
                        .foregroundStyle(KauriColor.ink)
                    Spacer()
                    KauriCloseButton(action: onClose)
                }
                .frame(height: 32)

                HStack(spacing: 10) {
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
                    Button(purpose == .add ? "Add" : "Save", action: submit)
                        .buttonStyle(.kauriPrimary)
                        .disabled(!canSubmit)
                        .opacity(canSubmit ? 1 : 0.45)
                }

                if let exact {
                    if purpose == .add {
                        matchRow(prefix: "Already on the map:", title: exact)
                    } else {
                        Text("\(exact) is already on the map.")
                            .kauriFont(.caption)
                            .foregroundStyle(KauriColor.muted)
                    }
                } else if purpose == .add, !suggestions.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(suggestions, id: \.self) { title in
                            matchRow(prefix: "Did you mean", title: title, suffix: "?")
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

    /// "Did you mean **Friction**?" — tap to use the existing dot.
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

    private func submit() {
        if let exact, purpose == .add {
            onPickExisting(exact)
        } else if canSubmit {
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
