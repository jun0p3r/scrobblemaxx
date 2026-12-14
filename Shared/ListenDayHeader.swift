import ScrobblemaxxCore
import SwiftUI

/// "Today · 12 listens", "Yesterday · 3 listens", or "Monday, December 7 · 8 listens".
struct ListenDayHeader: View {
    let day: ListenDay

    private var title: String {
        let calendar = Calendar.current
        if calendar.isDateInToday(day.date) { return String(localized: "Today") }
        if calendar.isDateInYesterday(day.date) { return String(localized: "Yesterday") }
        let sameYear = calendar.isDate(day.date, equalTo: .now, toGranularity: .year)
        return sameYear
            ? day.date.formatted(.dateTime.weekday(.wide).month(.wide).day())
            : day.date.formatted(date: .long, time: .omitted)
    }

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            Text("^[\(day.entries.count) listen](inflect: true)")
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
    }
}
