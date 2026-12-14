import ScrobblemaxxCore
import SwiftUI

/// A Form section listing skip rules, with a row for adding one. Used in Mac Settings and on
/// the iOS skip-rules screen.
struct SkipRulesSection: View {
    @ObservedObject var coordinator: ScrobbleCoordinator
    @State private var newField: SkipRule.Field = .artist
    @State private var newText = ""

    private var trimmedText: String { newText.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        Section {
            ForEach(coordinator.skipRules) { rule in
                HStack {
                    Text("\(rule.field.title) contains “\(rule.text)”")
                    Spacer()
                    Button("Remove", systemImage: "minus.circle") { remove(rule) }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                        .help("Remove this rule")
                }
            }
            .onDelete { coordinator.skipRules.remove(atOffsets: $0) }

            HStack {
                Picker("Field", selection: $newField) {
                    ForEach(SkipRule.Field.allCases) { field in
                        Text(field.title).tag(field)
                    }
                }
                .labelsHidden()
                .fixedSize()
                TextField("Contains…", text: $newText)
                    .onSubmit(add)
                Button("Add", action: add)
                    .disabled(trimmedText.isEmpty)
            }
        } header: {
            Text("Don't Scrobble")
        } footer: {
            Text("Tracks whose artist, title, or album contains this text aren't scrobbled or shown as Now Playing.")
        }
    }

    private func add() {
        guard !trimmedText.isEmpty else { return }
        coordinator.skipRules.append(SkipRule(field: newField, text: trimmedText))
        newText = ""
    }

    private func remove(_ rule: SkipRule) {
        coordinator.skipRules.removeAll { $0.id == rule.id }
    }
}
