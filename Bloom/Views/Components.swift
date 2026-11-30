import SwiftUI

// MARK: - Flow layout for chips

struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        let width = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row { var indices: [Int] = []; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = [Row()]
        for (i, view) in subviews.enumerated() {
            let size = view.sizeThatFits(.unspecified)
            let extra = rows[rows.count - 1].indices.isEmpty ? 0 : spacing
            if rows[rows.count - 1].width + extra + size.width > width, !rows[rows.count - 1].indices.isEmpty {
                rows.append(Row())
            }
            let gap = rows[rows.count - 1].indices.isEmpty ? 0 : spacing
            rows[rows.count - 1].indices.append(i)
            rows[rows.count - 1].width += gap + size.width
            rows[rows.count - 1].height = max(rows[rows.count - 1].height, size.height)
        }
        return rows.filter { !$0.indices.isEmpty }
    }
}

// MARK: - Rating

/// Rating from 1.0 to 5.0 in 0.1 steps. 0 means not rated yet.
struct RatingSlider: View {
    @Binding var rating: Double

    private var isRated: Bool { rating > 0 }

    var body: some View {
        VStack(spacing: 12) {
            HStack(alignment: .center, spacing: 14) {
                Text(isRated ? String(format: "%.1f", rating) : "–")
                    .font(Theme.title(40))
                    .monospacedDigit()
                    .foregroundStyle(isRated ? Theme.forestDark : Theme.bark.opacity(0.35))
                    .contentTransition(.numericText(value: rating))
                    .frame(minWidth: 70)
                StarsDisplay(rating: rating, size: 24)
            }
            .frame(maxWidth: .infinity)

            Slider(value: Binding(get: { isRated ? rating : 1 },
                                  set: { rating = ($0 * 10).rounded() / 10 }),
                   in: 1...5) {   // no `step`: it draws 41 tick marks; the setter rounds to 0.1 instead
                Text("Rating")
            } minimumValueLabel: {
                Text("1").font(.caption).foregroundStyle(Theme.bark)
            } maximumValueLabel: {
                Text("5").font(.caption).foregroundStyle(Theme.bark)
            } onEditingChanged: { editing in
                // Touching the slider counts as rating, even before it moves.
                if editing, !isRated { rating = 1 }
            }
            .tint(Theme.honey)
            .opacity(isRated ? 1 : 0.6)
            .accessibilityValue(isRated ? String(format: "%.1f out of 5", rating) : "Not rated")

            HStack {
                Text(isRated ? "Slide to fine-tune" : "Slide to rate")
                Spacer()
                if isRated {
                    Button("Clear") { withAnimation(.snappy) { rating = 0 } }
                        .buttonStyle(.borderless)
                        .foregroundStyle(Theme.moss)
                }
            }
            .font(.caption)
            .foregroundStyle(Theme.bark.opacity(0.8))
        }
        .sensoryFeedback(.selection, trigger: Int(rating))   // a tick at each whole number
    }
}

/// Read-only stars, filled to the exact decimal (4.3 fills 4 stars and 30% of the fifth).
struct StarsDisplay: View {
    let rating: Double
    var size: CGFloat = 12
    var showsValue = false
    var emptyColor: Color = Theme.bark.opacity(0.3)

    var body: some View {
        HStack(spacing: size > 18 ? 4 : 2) {
            if showsValue {
                Text(String(format: "%.1f", rating))
                    .font(.system(size: size + 1, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Theme.forestDark)
                    .lineLimit(1)
                    .fixedSize()   // never wrap "3.1" onto separate lines in tight rows
                    .padding(.trailing, 2)
            }
            ForEach(1...5, id: \.self) { i in
                let fill = min(max(rating - Double(i - 1), 0), 1)
                Image(systemName: "star")
                    .font(.system(size: size))
                    .foregroundStyle(emptyColor)
                    .overlay {
                        Image(systemName: "star.fill")
                            .font(.system(size: size))
                            .foregroundStyle(Theme.honey)
                            .mask(alignment: .leading) {
                                GeometryReader { g in
                                    Rectangle().frame(width: g.size.width * fill)
                                }
                            }
                    }
            }
        }
        .fixedSize()
        .accessibilityElement()
        .accessibilityLabel(String(format: "%.1f out of 5 stars", rating))
    }
}

// MARK: - Flavor axis selector (1–5 dots, tap again to clear)

struct FlavorAxisPicker: View {
    let axis: FlavorAxis
    @Binding var value: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(axis.label).font(.subheadline.weight(.medium)).foregroundStyle(Theme.forestDark)
            HStack(spacing: 6) {
                ForEach(1...5, id: \.self) { i in
                    Capsule()
                        .fill(i <= value ? Theme.forest : Theme.creamDeep)
                        .frame(height: 10)
                        .contentShape(Rectangle().inset(by: -10))
                        .onTapGesture { withAnimation(.snappy) { value = (value == i ? 0 : i) } }
                }
            }
            HStack {
                Text(axis.lowLabel)
                Spacer()
                Text(axis.highLabel)
            }
            .font(.caption2)
            .foregroundStyle(Theme.bark.opacity(0.8))
        }
        .accessibilityElement()
        .accessibilityLabel(axis.label)
        .accessibilityValue(value == 0 ? "Not set"
                            : "Step \(value) on a scale from \(axis.lowLabel) to \(axis.highLabel)")
        .accessibilityAdjustableAction { dir in
            switch dir {
            case .increment: value = min(5, value + 1)
            case .decrement: value = max(0, value - 1)
            default: break
            }
        }
    }
}

// MARK: - Tag picker (suggested + custom flavor notes)

struct TagPicker: View {
    @Binding var selection: [String]
    var suggestions: [String]
    @State private var custom = ""

    private var all: [String] {
        var seen = Set<String>()
        return (selection + suggestions).filter { seen.insert($0.lowercased()).inserted }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            FlowLayout(spacing: 8) {
                ForEach(all, id: \.self) { tag in
                    let on = selection.contains(tag)
                    Button {
                        withAnimation(.snappy) {
                            if on { selection.removeAll { $0 == tag } } else { selection.append(tag) }
                        }
                    } label: { Chip(text: tag, selected: on) }
                    .buttonStyle(.plain)
                }
            }
            HStack {
                TextField("Add your own note", text: $custom)
                    .textInputAutocapitalization(.words)
                    .submitLabel(.done)
                    .onSubmit(addCustom)
                Button("Add", action: addCustom)
                    .disabled(custom.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func addCustom() {
        let t = custom.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return }
        if !selection.contains(where: { $0.caseInsensitiveCompare(t) == .orderedSame }) {
            selection.append(t)
        }
        custom = ""
    }
}

// MARK: - Text field with quick suggestions

struct SuggestingField: View {
    let title: String
    @Binding var text: String
    let suggestions: [String]

    var body: some View {
        HStack {
            TextField(title, text: $text)
                .autocorrectionDisabled()   // names like "Moka" or "Comandante" shouldn't be "fixed"
                .roomyField()
            if !suggestions.isEmpty {
                Menu {
                    ForEach(suggestions, id: \.self) { s in
                        Button(s) { text = s }
                    }
                } label: {
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.footnote)
                        .foregroundStyle(Theme.moss)
                        .frame(width: 30, height: 30)
                }
                .accessibilityLabel("Suggestions for \(title)")
            }
        }
    }
}

/// Labeled value used in detail screens — only shown when there is a value.
struct InfoItem: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label.uppercased())
                .font(.caption2.weight(.semibold))
                .tracking(0.8)
                .foregroundStyle(Theme.bark)
            Text(value)
                .font(.body)
                .foregroundStyle(Theme.forestDark)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct InfoGrid: View {
    let items: [(String, String)]
    var body: some View {
        let filled = items.filter { !$0.1.isEmpty }
        if !filled.isEmpty {
            LazyVGrid(columns: [GridItem(.flexible(), alignment: .top), GridItem(.flexible(), alignment: .top)],
                      alignment: .leading, spacing: 16) {
                ForEach(filled, id: \.0) { InfoItem(label: $0.0, value: $0.1) }
            }
        }
    }
}

// MARK: - Form ergonomics

/// Makes a text field easy to hit: anywhere on its row (full width and height) focuses it,
/// not just the line of text.
private struct RoomyField: ViewModifier {
    @FocusState private var focused: Bool

    func body(content: Content) -> some View {
        content
            .focused($focused)
            .frame(maxWidth: .infinity, alignment: .leading)
            .rowWideTap { focused = true }
    }
}

extension View {
    func roomyField() -> some View { modifier(RoomyField()) }

    /// Extends the tappable area into the list row's own top and bottom padding
    /// without making the row any taller.
    func rowWideTap(_ action: @escaping () -> Void) -> some View {
        self
            .padding(.vertical, 10)
            .contentShape(Rectangle())
            .onTapGesture(perform: action)
            .padding(.vertical, -10)
    }
}

/// Text button for sheet toolbars. Extra side padding keeps short words like "Save"
/// in a pill rather than a near-circle on small phones.
struct SheetBarButton: View {
    let title: String
    var bold = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .fontWeight(bold ? .semibold : .regular)
                .padding(.horizontal, 10)
        }
    }
}

/// A date row that opens a calendar and closes it as soon as a day is picked.
/// With `includesTime`, a time picker sits beside it and picking a day keeps the time.
struct DateField: View {
    let title: String
    @Binding var date: Date
    var range: PartialRangeThrough<Date> = ...Date.distantFuture
    var includesTime = false
    @State private var open = false

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            Button { open = true } label: {
                Text(date.formatted(date: .abbreviated, time: .omitted))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Theme.creamDeep.opacity(0.7), in: Capsule())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.forest)
            .accessibilityLabel("\(title), \(date.formatted(date: .long, time: .omitted))")
            // A bottom sheet rather than a popover: on small phones a popover above
            // the row ran off the top of the screen.
            .sheet(isPresented: $open) {
                VStack(spacing: 4) {
                    Text(title)
                        .font(Theme.title(20))
                        .foregroundStyle(Theme.forestDark)
                        .padding(.top, 20)
                    DatePicker(title, selection: Binding(
                        get: { date },
                        set: { picked in
                            date = includesTime ? Self.day(of: picked, timeOf: date) : picked
                            open = false
                        }
                    ), in: range, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .labelsHidden()
                    .tint(Theme.forest)
                    .padding(.horizontal, 16)
                    Spacer(minLength: 0)
                }
                .presentationDetents([.height(470)])
                .presentationDragIndicator(.visible)
                .presentationBackground(Theme.cream)
            }
            if includesTime {
                DatePicker("Time", selection: $date, displayedComponents: .hourAndMinute)
                    .labelsHidden()
            }
        }
        .rowWideTap { open = true }
    }

    /// The calendar day of `day` at the hour and minute of `time`.
    private static func day(of day: Date, timeOf time: Date) -> Date {
        let cal = Calendar.current
        let t = cal.dateComponents([.hour, .minute, .second], from: time)
        return cal.date(bySettingHour: t.hour ?? 0, minute: t.minute ?? 0, second: t.second ?? 0, of: day) ?? day
    }
}
