import SwiftUI

/// Loads a value when shown (and again whenever `id` changes), showing progress, an error,
/// or an empty message until there is something to display.
struct AsyncContent<Value, Content: View>: View {
    let id: AnyHashable
    let emptyMessage: String
    let isEmpty: (Value) -> Bool
    let load: () async throws -> Value?
    @ViewBuilder let content: (Value) -> Content

    @State private var phase = Phase.loading

    private enum Phase {
        case loading
        case loaded(Value)
        case empty
        case failed(String)
    }

    var body: some View {
        VStack {
            switch phase {
            case .loading:
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .loaded(let value):
                content(value)
            case .empty:
                PageMessage(symbol: "tray", title: "Nothing Here Yet", message: emptyMessage)
            case .failed(let message):
                PageMessage(symbol: "exclamationmark.triangle", title: "Couldn't Load", message: message)
            }
        }
        .task(id: id) { await run() }
    }

    private func run() async {
        phase = .loading
        do {
            if let value = try await load(), !isEmpty(value) {
                phase = .loaded(value)
            } else {
                phase = .empty
            }
        } catch is CancellationError {
            return
        } catch let error as URLError where error.code == .cancelled {
            return
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }
}

extension AsyncContent where Value: Collection {
    init(
        id: AnyHashable,
        emptyMessage: String,
        load: @escaping () async throws -> Value?,
        @ViewBuilder content: @escaping (Value) -> Content
    ) {
        self.init(id: id, emptyMessage: emptyMessage, isEmpty: { $0.isEmpty }, load: load, content: content)
    }
}
