import SwiftUI

/// Loads a value when shown (and again whenever `key` changes), showing progress, an error,
/// or an empty message until there is something to display. Results are kept in the window's
/// `PageDataCache` under `key`, so the key must name both the data and its parameters.
struct AsyncContent<Value, Content: View>: View {
    let key: String
    let emptyMessage: String
    let isEmpty: (Value) -> Bool
    let load: () async throws -> Value?
    @ViewBuilder let content: (Value) -> Content

    @Environment(\.pageDataCache) private var cache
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
        .task(id: key) { await run() }
    }

    private func run() async {
        if let cached = cache?.lookup(key), cached.hit {
            show(cached.value as? Value)
            return
        }
        phase = .loading
        do {
            let value = try await load()
            cache?.store(value, for: key)
            show(value)
        } catch is CancellationError {
            return
        } catch let error as URLError where error.code == .cancelled {
            return
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    private func show(_ value: Value?) {
        if let value, !isEmpty(value) {
            phase = .loaded(value)
        } else {
            phase = .empty
        }
    }
}

extension AsyncContent where Value: Collection {
    init(
        key: String,
        emptyMessage: String,
        load: @escaping () async throws -> Value?,
        @ViewBuilder content: @escaping (Value) -> Content
    ) {
        self.init(key: key, emptyMessage: emptyMessage, isEmpty: { $0.isEmpty }, load: load, content: content)
    }
}
