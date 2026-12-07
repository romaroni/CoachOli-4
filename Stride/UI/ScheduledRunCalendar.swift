import SwiftUI

struct ScheduledRunCalendar: View {
    @Binding var selectedDate: Date
    let sessions: [PlannedSession]
    let history: [RunRecord]
    var reported: [ReportedRun] = []
    @State private var displayedMonth = Date()
    private let calendar = TrainingCalendar.monday
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)

    private var monthStart: Date {
        calendar.dateInterval(of: .month, for: displayedMonth)?.start ?? displayedMonth
    }
    private func runCount(on date: Date) -> Int {
        sessions.filter { calendar.isDate($0.scheduledDate, inSameDayAs: date) }.count
    }
    private func moveMonth(_ offset: Int) {
        if let date = calendar.date(byAdding: .month, value: offset, to: monthStart) {
            displayedMonth = date
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Button { moveMonth(-1) } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44) }
                    .accessibilityLabel("Previous month")
                Spacer()
                Text(displayedMonth.formatted(.dateTime.month(.wide).year())).font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button { moveMonth(1) } label: { Image(systemName: "chevron.right").frame(width: 44, height: 44) }
                    .accessibilityLabel("Next month")
            }.buttonStyle(.borderless)
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(Array(CalendarMonth.weekdays(calendar: calendar).enumerated()), id: \.offset) { _, symbol in
                    Text(symbol).font(.caption).foregroundStyle(OliviaTheme.charcoal)
                        .accessibilityHidden(true)
                }
                ForEach(CalendarMonth.cells(containing: displayedMonth, calendar: calendar)) { cell in
                    if let date = cell.date {
                        let count = runCount(on: date)
                        let selected = calendar.isDate(date, inSameDayAs: selectedDate)
                        let completed = history.contains { $0.finished && calendar.isDate($0.startedAt, inSameDayAs: date) } || reported.contains { $0.status == .completed && calendar.isDate($0.date, inSameDayAs: date) }
                        let partial = history.contains { !$0.finished && calendar.isDate($0.startedAt, inSameDayAs: date) } || reported.contains { $0.status == .endedEarly && calendar.isDate($0.date, inSameDayAs: date) }
                        Button { selectedDate = date } label: {
                            VStack(spacing: 3) {
                                Text("\(calendar.component(.day, from: date))")
                                    .font(.body.weight(count > 0 || selected ? .bold : .regular))
                                HStack(spacing: 3) {
                                    if completed { Circle().fill(OliviaTheme.charcoal).frame(width: 6, height: 6) }
                                    if count > 0 { Circle().fill(OliviaTheme.olive).frame(width: 6, height: 6) }
                                    if partial { Circle().stroke(OliviaTheme.charcoal, lineWidth: 1).frame(width: 6, height: 6) }
                                    if !completed && !partial && count == 0 {
                                        Circle().stroke(OliviaTheme.charcoal, lineWidth: 1).frame(width: 6, height: 6)
                                            .opacity(calendar.isDateInToday(date) ? 1 : 0)
                                    }
                                }.frame(height: 6)
                            }
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .foregroundStyle(OliviaTheme.charcoal)
                            .background(selected ? OliviaTheme.charcoal.opacity(0.07) : Color.clear, in: RoundedRectangle(cornerRadius: 2))
                            .overlay {
                                if calendar.isDateInToday(date) {
                                    RoundedRectangle(cornerRadius: 2).strokeBorder(OliviaTheme.charcoal, lineWidth: 1)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(date.formatted(date: .complete, time: .omitted)), \(count) scheduled runs\(completed ? ", completed run" : "")\(partial ? ", ended early" : "")")
                        .accessibilityAddTraits(selected ? [.isSelected] : [])
                    } else {
                        Color.clear.frame(height: 44).accessibilityHidden(true)
                    }
                }
            }
            HStack {
                Label("Done", systemImage: "circle.fill").font(.caption2).foregroundStyle(OliviaTheme.charcoal)
                Label("Planned", systemImage: "circle.fill").font(.caption2).foregroundStyle(OliviaTheme.olive)
                Label("Today / rest", systemImage: "circle").font(.caption2).foregroundStyle(OliviaTheme.charcoal)
                Spacer()
                Button("Today") { selectedDate = Date(); displayedMonth = selectedDate }.buttonStyle(.borderless)
            }
        }
        .onAppear { displayedMonth = selectedDate }
        .onChange(of: selectedDate) { _, date in displayedMonth = date }
    }
}
