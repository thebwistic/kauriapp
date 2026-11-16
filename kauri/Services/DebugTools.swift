import Foundation
import SwiftData

#if DEBUG
/// Test-build helpers (shown in general settings → Debug).
enum DebugTools {
    /// Pretends `days` have passed for every node: moves each last review back.
    /// Never-practised nodes stay neutral.
    static func ageAllNodes(by days: Double, in context: ModelContext) {
        let nodes = (try? context.fetch(FetchDescriptor<Node>())) ?? []
        for node in nodes where node.reviewCount > 0 {
            node.mastery = MasteryEngine.aged(node.mastery, by: days)
        }
        try? context.save()
    }
}
#endif
