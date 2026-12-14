import ScrobblemaxxCore
import SwiftUI

/// A toolbar button that opens a calendar for jumping the Listens list to a past day, and
/// back to the latest listens.
struct JumpToDateButton: View {
    @ObservedObject var model: ListensBrowserModel
    @State private var showingPicker = false
    @State private var day = Date.now

    var body: some View {
        Button(action: showPicker) {
            Label("Jump to Date", systemImage: model.startDay == nil ? "calendar" : "calendar.badge.clock")
        }
        .help(helpText)
        .popover(isPresented: $showingPicker, arrowEdge: .bottom) {
            picker
        }
    }

    private var helpText: String {
        guard let startDay = model.startDay else { return String(localized: "Jump to a date") }
        return String(localized: "Showing listens up to \(startDay.formatted(date: .abbreviated, time: .omitted))")
    }

    private var picker: some View {
        VStack(spacing: 12) {
            DatePicker("Day", selection: $day, in: ...Date.now, displayedComponents: .date)
                .datePickerStyle(.graphical)
                .labelsHidden()
            HStack {
                Button("Show Latest", action: showLatest)
                    .disabled(model.startDay == nil)
                Spacer()
                Button("Go", action: go)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding()
        .frame(minWidth: 280)
        #if os(iOS)
        .presentationCompactAdaptation(.popover)
        #endif
    }

    private func showPicker() {
        day = model.startDay ?? .now
        showingPicker = true
    }

    private func go() {
        showingPicker = false
        let isToday = Calendar.current.isDateInToday(day)
        Task { await model.jump(to: isToday ? nil : day) }
    }

    private func showLatest() {
        showingPicker = false
        Task { await model.jump(to: nil) }
    }
}
