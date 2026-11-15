import SwiftUI

/// Things on screen the info cards point at.
enum TipTarget: Hashable {
    case map, strongLink, fadingLink, camera
}

/// Collects the on-screen bounds of each tip target.
struct TipTargetKey: PreferenceKey {
    static let defaultValue: [TipTarget: Anchor<CGRect>] = [:]
    static func reduce(value: inout [TipTarget: Anchor<CGRect>], nextValue: () -> [TipTarget: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

extension View {
    /// Marks this view as something the info cards can spotlight.
    func tipTarget(_ target: TipTarget) -> some View {
        // transform (not set) so targets inside this view are kept too.
        transformAnchorPreference(key: TipTargetKey.self, value: .bounds) { $0[target] = $1 }
    }
}
