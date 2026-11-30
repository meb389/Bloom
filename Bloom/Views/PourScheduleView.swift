import SwiftUI

/// Timing screen for a brew. Its stages, fields and copy follow the brew method (see `BrewStyle`):
/// bloom & pulses for pour-style brews, pre-infusion & extraction for espresso, and so on.
struct PourScheduleView: View {
    let style: BrewStyle
    @Binding var schedule: PourSchedule
    @Binding var totalSeconds: Int?

    var body: some View {
        Form {
            Group {
                stageSection(style.firstStage, step: $schedule.bloom)

                if style.repeatsSecondStage {
                    ForEach($schedule.pulses) { $pulse in
                        stageSection(style.secondStage, step: $pulse, number: number(of: pulse), showFooter: false)
                    }
                    Section {
                        Button(action: addPulse) {
                            Label("Add \(style.secondStage.name.lowercased())", systemImage: "plus")
                        }
                    } footer: {
                        Text(style.secondStage.footer)
                    }
                } else if !schedule.pulses.isEmpty {
                    stageSection(style.secondStage, step: $schedule.pulses[0])
                }

                Section {
                    TimeRow(title: style.totalLabel, seconds: $totalSeconds, entry: style.totalEntry)
                } header: {
                    Text("Finish")
                } footer: {
                    Text(style.totalFooter)
                }
            }
            .listRowBackground(Theme.creamLight)
        }
        .bloomScreen()
        .navigationTitle(style.screenTitle)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            // Methods with a single following stage always show it.
            if !style.repeatsSecondStage, schedule.pulses.isEmpty { schedule.pulses.append(PourStep()) }
        }
        .onChange(of: schedule) { _, new in
            if let total = style.computedTotal(new) { totalSeconds = total }
        }
    }

    @ViewBuilder
    private func stageSection(_ spec: StageSpec, step: Binding<PourStep>, number: Int? = nil,
                              showFooter: Bool = true) -> some View {
        Section {
            ForEach(Array(spec.fields.enumerated()), id: \.offset) { _, field in
                FieldRow(field: field, step: step)
            }
        } header: {
            HStack {
                Label(number.map { "\(spec.name) \($0)" } ?? spec.name, systemImage: spec.symbol)
                if let number {
                    Spacer()
                    Button(role: .destructive) {
                        let id = step.wrappedValue.id
                        withAnimation { schedule.pulses.removeAll { $0.id == id } }
                    } label: {
                        Image(systemName: "minus.circle")
                    }
                    .accessibilityLabel("Remove \(spec.name.lowercased()) \(number)")
                }
            }
        } footer: {
            if showFooter { Text(spec.footer) }
        }
    }

    private func number(of pulse: PourStep) -> Int {
        (schedule.pulses.firstIndex { $0.id == pulse.id } ?? 0) + 1
    }

    /// New pulses carry over the previous pulse's temperature and steep time.
    private func addPulse() {
        var next = PourStep()
        let previous = schedule.pulses.last
        next.temp = previous?.temp ?? schedule.bloom.temp
        next.seconds = previous?.seconds
        withAnimation { schedule.pulses.append(next) }
    }
}

/// One editable field of a stage.
struct FieldRow: View {
    let field: StageField
    @Binding var step: PourStep

    var body: some View {
        switch field {
        case .time(let label, let entry):
            TimeRow(title: label, seconds: $step.seconds, entry: entry)
        case .number(let label, let unit, let key, _):
            NumberRow(title: label, unit: unit, value: $step[dynamicMember: key])
        case .setting(let label, let suggestions, _):
            HStack {
                Text(label)
                Spacer()
                SuggestingField(title: "–", text: Binding(
                    get: { step.setting ?? "" },
                    set: { step.setting = $0.isEmpty ? nil : $0 }
                ), suggestions: suggestions)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 170)
            }
        }
    }
}

// MARK: - Rows

/// Decimal entry that updates its value as you type (no need to press return).
struct NumberRow: View {
    let title: String
    let unit: String
    @Binding var value: Double?
    @State private var text: String
    @FocusState private var focused: Bool

    init(title: String, unit: String, value: Binding<Double?>) {
        self.title = title
        self.unit = unit
        self._value = value
        self._text = State(initialValue: value.wrappedValue?.clean ?? "")
    }

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            TextField("–", text: $text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 90)
                .focused($focused)
            Text(unit).foregroundStyle(Theme.bark).frame(width: 34, alignment: .leading)
        }
        .rowWideTap { focused = true }   // tap anywhere on the row, not just the small number box
        .onChange(of: text) { _, new in
            value = Double(new.trimmed.replacingOccurrences(of: ",", with: "."))
        }
        .onChange(of: value) { _, new in
            if !focused { text = new?.clean ?? "" }
        }
    }
}

/// Duration entry backed by a number of seconds. `entry` decides whether it's typed as m:ss, seconds or hours.
struct TimeRow: View {
    let title: String
    @Binding var seconds: Int?
    let entry: TimeEntry
    @State private var text: String
    @FocusState private var focused: Bool

    init(title: String, seconds: Binding<Int?>, entry: TimeEntry = .clock) {
        self.title = title
        self._seconds = seconds
        self.entry = entry
        self._text = State(initialValue: seconds.wrappedValue.map(entry.edit) ?? "")
    }

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            TextField(entry.placeholder, text: $text)
                .keyboardType(entry == .clock ? .numbersAndPunctuation : .decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 90)
                .focused($focused)
            Text(entry.unit).foregroundStyle(Theme.bark).frame(width: 34, alignment: .leading)
        }
        .rowWideTap { focused = true }   // tap anywhere on the row, not just the small number box
        .onChange(of: text) { _, new in seconds = entry.parse(new) }
        .onChange(of: seconds) { _, new in
            // Keep the text in sync when the value changes from outside (e.g. "Use last settings").
            if !focused { text = new.map(entry.edit) ?? "" }
        }
        .onChange(of: focused) { _, isFocused in
            if !isFocused { text = seconds.map(entry.edit) ?? "" }   // tidy "45" → "0:45"
        }
    }
}

// MARK: - Read-only display for the brew detail screen

struct PourScheduleSummary: View {
    let schedule: PourSchedule
    let style: BrewStyle

    private var rows: [(label: String, text: String)] {
        var out: [(String, String)] = []
        let first = style.firstStage.describe(schedule.bloom)
        if !first.isEmpty { out.append((style.firstStage.name, first)) }
        let following = style.followingStages(schedule).filter { !$0.isEmpty }
        for (i, step) in following.enumerated() {
            let text = style.secondStage.describe(step)
            guard !text.isEmpty else { continue }
            let name = style.repeatsSecondStage ? "\(style.secondStage.name) \(i + 1)" : style.secondStage.name
            out.append((name, text))
        }
        return out
    }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { i, row in
                if i > 0 { Divider().overlay(Theme.creamDeep) }
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(row.label)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Theme.forestDark)
                        .frame(width: 96, alignment: .leading)
                    Text(row.text)
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(Theme.bark)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .multilineTextAlignment(.trailing)
                }
                .padding(.vertical, 8)
            }
        }
    }
}
