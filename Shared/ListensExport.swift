import CoreTransferable
import ScrobblemaxxCore
import SwiftUI
import UniformTypeIdentifiers

/// The listens currently shown in the browser, shared or saved as a CSV file.
struct ListensExport: Transferable {
    let entries: [ListenEntry]

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { export in
            Data(ListensCSV.make(from: export.entries).utf8)
        }
        .suggestedFileName("Listens.csv")
    }
}

/// A Share button that exports the visible listens as CSV.
struct ExportListensButton: View {
    let entries: [ListenEntry]

    var body: some View {
        ShareLink(
            item: ListensExport(entries: entries),
            preview: SharePreview("^[\(entries.count) listen](inflect: true) as CSV")
        ) {
            Label("Export as CSV…", systemImage: "square.and.arrow.up")
        }
        .disabled(entries.isEmpty)
        .help("Share or save the listens shown here as a spreadsheet file")
    }
}
