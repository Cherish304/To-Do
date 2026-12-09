import NotchCore
import SwiftUI
import TodoCore

struct CompletionCalendar: View {
    let items: [TodoItem]
    @Environment(\.locale) private var locale
    @State private var displayedMonth = Date()
    @State private var selectedDay = Date()

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        calendar.timeZone = .autoupdatingCurrent
        return calendar
    }

    var body: some View {
        let calendar = calendar
        let byDay = items.reduce(into: [Date: [TodoItem]]()) { days, task in
            if let completedAt = task.completedAt {
                days[calendar.startOfDay(for: completedAt), default: []].append(task)
            }
        }
        let selected = byDay[calendar.startOfDay(for: selectedDay)] ?? []

        HStack(alignment: .top, spacing: 20) {
            VStack(alignment: .leading, spacing: 12) {
                monthHeader
                monthGrid(calendar: calendar, byDay: byDay)
                legend
            }
            .padding(14)
            .frame(width: 354)
            .background(.quaternary.opacity(0.22), in: RoundedRectangle(cornerRadius: 14))
            Divider()
            dayDetails(selected)
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var monthHeader: some View {
        HStack(spacing: 8) {
            Text(displayedMonth, format: .dateTime.year().month(.wide).locale(locale))
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            Spacer()
            if !calendar.isDate(displayedMonth, equalTo: .now, toGranularity: .month) {
                Button(appText("Today", "今天")) {
                    displayedMonth = .now
                    selectedDay = .now
                }
                .controlSize(.small)
            }
            monthButton("chevron.left", title: appText("Previous month", "上个月"), offset: -1)
            monthButton("chevron.right", title: appText("Next month", "下个月"), offset: 1)
                .disabled(calendar.isDate(displayedMonth, equalTo: .now, toGranularity: .month))
        }
        .frame(height: 28)
    }

    private func monthButton(_ symbol: String, title: String, offset: Int) -> some View {
        Button {
            guard let month = calendar.dateInterval(of: .month, for: displayedMonth),
                let next = calendar.date(byAdding: .month, value: offset, to: month.start)
            else { return }
            displayedMonth = next
            selectedDay = calendar.isDate(next, equalTo: .now, toGranularity: .month) ? .now : next
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .frame(width: 17, height: 22)
        }
        .accessibilityLabel(title)
        .help(title)
    }

    private func monthGrid(calendar: Calendar, byDay: [Date: [TodoItem]]) -> some View {
        let month = calendar.dateInterval(of: .month, for: displayedMonth)
        let start = month?.start ?? calendar.startOfDay(for: displayedMonth)
        let dayCount = calendar.range(of: .day, in: .month, for: start)?.count ?? 0
        let leading = (calendar.component(.weekday, from: start) - calendar.firstWeekday + 7) % 7
        let symbols = calendar.shortStandaloneWeekdaySymbols
        return LazyVGrid(columns: columns, spacing: 6) {
            ForEach(0..<7) { index in
                Text(symbols[(index + calendar.firstWeekday - 1) % 7])
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .frame(height: 18)
            }
            ForEach(0..<42) { index in
                let day = index - leading
                if (0..<dayCount).contains(day),
                    let date = calendar.date(byAdding: .day, value: day, to: start)
                {
                    dayButton(date, count: byDay[date]?.count ?? 0, calendar: calendar)
                } else {
                    Color.clear.frame(height: 36).accessibilityHidden(true)
                }
            }
        }
    }

    private func dayButton(_ date: Date, count: Int, calendar: Calendar) -> some View {
        let isSelected = calendar.isDate(selectedDay, inSameDayAs: date)
        let isToday = calendar.isDateInToday(date)
        let foreground: Color =
            count >= 7 ? .white : count > 0 ? Color(red: 0.09, green: 0.21, blue: 0.39) : .primary
        let spokenDate = date.formatted(
            .dateTime.weekday(.wide).year().month().day().locale(locale))
        let shape = RoundedRectangle(cornerRadius: 7)
        return Button {
            selectedDay = date
        } label: {
            Text(calendar.component(.day, from: date), format: .number)
                .font(.system(.body, design: .rounded).weight(isToday ? .bold : .medium))
                .monospacedDigit()
                .foregroundStyle(foreground)
                .frame(maxWidth: .infinity)
                .frame(height: 36)
                .background(heatColor(count), in: shape)
                .overlay {
                    shape.strokeBorder(isSelected ? Color.accentColor : .clear, lineWidth: 2)
                }
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(spokenDate)
        .accessibilityValue(appText("\(count) completed", "完成 \(count) 项"))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var legend: some View {
        HStack(spacing: 5) {
            Spacer()
            Text(appText("Less", "少"))
            ForEach([0, 1, 2, 4, 7], id: \.self) { count in
                RoundedRectangle(cornerRadius: 3)
                    .fill(heatColor(count))
                    .frame(width: 12, height: 12)
            }
            Text(appText("More", "多"))
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .accessibilityHidden(true)
    }

    private func dayDetails(_ items: [TodoItem]) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(selectedDay, format: .dateTime.weekday(.wide).month(.wide).day().locale(locale))
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            Text(appText("\(items.count) completed", "完成 \(items.count) 项"))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Divider()
            if items.isEmpty {
                Text(appText("No tasks completed on this date.", "这天没有完成任务。"))
                    .foregroundStyle(.secondary)
                    .padding(.top, 5)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(items) { item in
                            CompletionEntry(item: item, dateStyle: .omitted, showTime: true)
                                .padding(.vertical, 8)
                            Divider()
                        }
                    }
                }
            }
        }
        .padding(.top, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func heatColor(_ count: Int) -> Color {
        switch count {
        case 0: .secondary.opacity(0.12)
        case 1: Color(red: 0.86, green: 0.93, blue: 1)
        case 2...3: Color(red: 0.70, green: 0.84, blue: 0.99)
        case 4...6: Color(red: 0.49, green: 0.72, blue: 0.96)
        default: Color(red: 0.16, green: 0.40, blue: 0.72)
        }
    }
}

struct CompletionEntry: View {
    let item: TodoItem
    let dateStyle: Date.FormatStyle.DateStyle
    var showTime = false
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: item.parentID == nil ? "checkmark.circle" : "arrow.turn.down.right")
                .foregroundStyle(Color.accentColor)
                .padding(.top, 2)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .fontWeight(.medium)
                    .fixedSize(horizontal: false, vertical: true)
                if let date = item.completedAt {
                    Text(
                        date,
                        format: Date.FormatStyle(
                            date: dateStyle, time: showTime ? .shortened : .omitted, locale: locale
                        )
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}
