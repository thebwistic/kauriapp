//
//  ContentView.swift
//  kauri
//
//  Created by Jonathan G on 15/11/2026.
//
import SwiftUI
import SwiftData

/// Temporary shell: lists maps and their concepts so the models can be checked.
/// Replaced by the map canvas (build step 3) and sidebar (step 4).
struct ContentView: View {
    @Query(filter: #Predicate<StudyMap> { !$0.isArchived }, sort: \StudyMap.createdAt)
    private var maps: [StudyMap]
    @State private var selection: StudyMap?

    var body: some View {
        NavigationSplitView {
            List(maps, selection: $selection) { map in
                NavigationLink(map.name, value: map)
            }
            .navigationTitle("Maps")
        } detail: {
            if let map = selection ?? maps.first {
                List {
                    Section("Concepts") {
                        ForEach(map.nodes.sorted { $0.importance > $1.importance }) { node in
                            Text(node.title)
                        }
                    }
                    Section("Links") {
                        ForEach(map.links) { link in
                            Text("\(link.from?.title ?? "?") — \(link.to?.title ?? "?") · \(link.strength, format: .percent.precision(.fractionLength(0)))")
                        }
                    }
                }
                .navigationTitle(map.name)
            } else {
                Text("No maps")
            }
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(.preview)
}
