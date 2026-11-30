import Foundation

/// How the timing screen is laid out for a brew method. The data underneath is always a
/// `PourSchedule` (a first stage plus following stages); only the labels and fields change.
enum BrewStyle {
    case pulses      // Pour Over, Chemex, AeroPress, French Press, Drip (and anything unrecognised)
    case espresso
    case moka
    case coldBrew
    case siphon

    static func forMethod(_ method: String) -> BrewStyle {
        let m = method.lowercased()
        if m.contains("espresso") { return .espresso }
        if m.contains("moka") { return .moka }
        if m.contains("cold") { return .coldBrew }
        if m.contains("siphon") || m.contains("syphon") || m.contains("vacuum") { return .siphon }
        return .pulses
    }

    /// Row label on Log a Brew and header on the brew detail page.
    var title: String {
        switch self {
        case .pulses: "Bloom & pulses"
        case .espresso: "Pre-infusion & extraction"
        case .moka: "Heat & flow"
        case .coldBrew: "Steep & dilute"
        case .siphon: "Brew & drawdown"
        }
    }

    var screenTitle: String {
        switch self {
        case .pulses: "Bloom & Pulses"
        case .espresso: "Pre-infusion & Extraction"
        case .moka: "Heat & Flow"
        case .coldBrew: "Steep & Dilute"
        case .siphon: "Brew & Drawdown"
        }
    }

    /// Only pour-style brews can add more than one following stage.
    var repeatsSecondStage: Bool { self == .pulses }

    // MARK: Stages

    var firstStage: StageSpec {
        switch self {
        case .pulses:
            StageSpec(name: "Bloom", symbol: "drop", fields: [
                .time("Bloom time", .clock),
                .number("Temperature", unit: "°C", \.temp),
                .number("Water", unit: "g", \.water),
            ], footer: "How long the grounds bloom before your first pulse.")
        case .espresso:
            StageSpec(name: "Pre-infusion", symbol: "drop.halffull", fields: [
                .time("Pre-infusion time", .seconds),
                .number("Pressure", unit: "bar", \.pressure),
                .number("Temperature", unit: "°C", \.temp),
            ], footer: "The low-pressure soak before full pressure. Leave it blank if your machine doesn't pre-infuse.")
        case .moka:
            StageSpec(name: "Heat-up", symbol: "flame", fields: [
                .number("Starting water", unit: "°C", \.temp),
                .setting("Heat", suggestions: ["Low", "Medium-low", "Medium", "High"], display: { "\($0) heat" }),
                .time("Time to first flow", .clock),
            ], footer: "Starting with hot water in the base shortens the heat-up and avoids a baked, bitter taste.")
        case .coldBrew:
            StageSpec(name: "Steep", symbol: "snowflake", fields: [
                .time("Steep time", .hours),
                .number("Temperature", unit: "°C", \.temp),
                .setting("Where", suggestions: ["Fridge", "Counter"], display: { $0 }),
            ], footer: "Most cold brew steeps 12–24 hours, in the fridge or on the counter.")
        case .siphon:
            StageSpec(name: "Brew", symbol: "flask", fields: [
                .number("Water temp", unit: "°C", \.temp),
                .time("Contact time", .clock),
                .setting("Stirs", suggestions: ["1", "2", "3"], display: { $0 == "1" ? "1 stir" : "\($0) stirs" }),
            ], footer: "Contact time runs from adding the coffee to the upper chamber until you take away the heat.")
        }
    }

    var secondStage: StageSpec {
        switch self {
        case .pulses:
            StageSpec(name: "Pulse", symbol: "drop.fill", fields: [
                .time("Steep time", .clock),
                .number("Temperature", unit: "°C", \.temp),
                .number("Pour to", unit: "g", \.water, prefix: "to "),
            ], footer: "Steep time is how long you wait after this pulse before the next one (or before the drawdown finishes). “Pour to” is your scale reading at the end of the pulse.")
        case .espresso:
            StageSpec(name: "Extraction", symbol: "cup.and.saucer", fields: [
                .time("Extraction time", .seconds),
                .number("Pressure", unit: "bar", \.pressure),
                .number("Temperature", unit: "°C", \.temp),
            ], footer: "From reaching full pressure until you stop the shot. Your yield goes in Water / yield on the previous screen.")
        case .moka:
            StageSpec(name: "Flow", symbol: "drop.fill", fields: [
                .time("Flow time", .clock),
            ], footer: "From the first coffee appearing until you take the pot off the heat, ideally just before it sputters.")
        case .coldBrew:
            StageSpec(name: "Dilute", symbol: "drop", fields: [
                .number("Water added", unit: "g", \.water),
                .setting("Serve", suggestions: ["Over ice", "Straight", "With milk"], display: { $0 }),
            ], footer: "Leave it blank if you drink the concentrate as it is.")
        case .siphon:
            StageSpec(name: "Drawdown", symbol: "arrow.down.to.line", fields: [
                .time("Drawdown time", .clock),
            ], footer: "From taking away the heat until the coffee has drawn down into the lower bowl.")
        }
    }

    // MARK: Totals

    var totalLabel: String {
        switch self {
        case .espresso: "Shot time"
        case .coldBrew: "Total steep time"
        default: "Total brew time"
        }
    }

    var totalEntry: TimeEntry {
        switch self {
        case .espresso: .seconds
        case .coldBrew: .hours
        default: .clock
        }
    }

    var totalFooter: String {
        switch self {
        case .pulses: "Adds up automatically from the bloom and steep times. You can still adjust it."
        case .espresso: "Pre-infusion plus extraction. Adjust it if you time shots from the first drip."
        case .moka: "Time to first flow plus flow time. You can still adjust it."
        case .coldBrew: "Fills in from the steep time. You can still adjust it."
        case .siphon: "Contact time plus drawdown. You can still adjust it."
        }
    }

    func totalText(_ seconds: Int) -> String {
        self == .espresso ? "\(totalEntry.display(seconds)) shot" : "\(totalEntry.display(seconds)) total"
    }

    /// The stages this style shows: every pulse for pour-style brews, otherwise just the first following stage.
    func followingStages(_ schedule: PourSchedule) -> [PourStep] {
        repeatsSecondStage ? schedule.pulses : Array(schedule.pulses.prefix(1))
    }

    func computedTotal(_ schedule: PourSchedule) -> Int? {
        let times = ([schedule.bloom] + followingStages(schedule)).compactMap(\.seconds)
        return times.isEmpty ? nil : times.reduce(0, +)
    }

    // MARK: Summary

    /// Short line for the Log a Brew row and the brew list, e.g. "Bloom 0:45 · 2 pulses".
    func summary(_ schedule: PourSchedule) -> String? {
        let first = schedule.bloom
        let next = followingStages(schedule).filter { !$0.isEmpty }
        let second = next.first
        var parts: [String] = []

        switch self {
        case .pulses:
            if let s = first.seconds { parts.append("Bloom \(TimeEntry.clock.display(s))") }
            else if !first.isEmpty, !next.isEmpty { parts.append("Bloom") }
            if !next.isEmpty { parts.append("\(next.count) pulse\(next.count == 1 ? "" : "s")") }
        case .espresso:
            if let s = first.seconds { parts.append("Pre-infusion \(TimeEntry.seconds.display(s))") }
            if let p = second?.pressure ?? first.pressure { parts.append("\(p.clean) bar") }
        case .moka:
            if let h = first.setting { parts.append("\(h) heat") }
            if let s = second?.seconds { parts.append("Flow \(TimeEntry.clock.display(s))") }
        case .coldBrew:
            if let s = first.seconds { parts.append("Steep \(TimeEntry.hours.display(s))") }
            if let w = first.setting { parts.append(w) }
        case .siphon:
            if let s = first.seconds { parts.append("Contact \(TimeEntry.clock.display(s))") }
            if let s = second?.seconds { parts.append("Drawdown \(TimeEntry.clock.display(s))") }
        }

        // Nothing stage-specific recorded but there is a temperature (e.g. older brews).
        if parts.isEmpty, let t = schedule.leadTemp { parts.append("\(t.clean)°C") }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

// MARK: - Stage & field definitions

struct StageSpec {
    let name: String
    let symbol: String
    let fields: [StageField]
    let footer: String

    /// Read-only line for the brew detail page, e.g. "0:45 · 96°C · 45 g".
    func describe(_ step: PourStep) -> String {
        fields.compactMap { $0.display(step) }.joined(separator: " · ")
    }
}

enum StageField {
    case time(String, TimeEntry)
    case number(String, unit: String, WritableKeyPath<PourStep, Double?>, prefix: String = "")
    case setting(String, suggestions: [String], display: (String) -> String)

    var label: String {
        switch self {
        case .time(let l, _), .number(let l, _, _, _), .setting(let l, _, _): l
        }
    }

    func display(_ step: PourStep) -> String? {
        switch self {
        case .time(_, let entry):
            return step.seconds.map(entry.display)
        case .number(_, let unit, let key, let prefix):
            guard let v = step[keyPath: key] else { return nil }
            return prefix + v.clean + (unit == "°C" ? unit : " \(unit)")
        case .setting(_, _, let format):
            guard let s = step.setting, !s.isEmpty else { return nil }
            return format(s)
        }
    }
}

/// How a duration is typed and shown.
enum TimeEntry {
    case clock     // m:ss
    case seconds   // short times like espresso: a bare number means seconds
    case hours     // cold brew

    var placeholder: String {
        switch self {
        case .clock: "m:ss"
        case .seconds, .hours: "–"   // the unit ("s" / "h") sits beside the field
        }
    }

    var unit: String {
        switch self {
        case .clock: ""
        case .seconds: "s"
        case .hours: "h"
        }
    }

    /// Text shown in the field while editing.
    func edit(_ s: Int) -> String {
        switch self {
        case .clock: formatDuration(s)
        case .seconds: "\(s)"
        case .hours: (Double(s) / 3600).clean
        }
    }

    func parse(_ text: String) -> Int? {
        let t = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard !t.isEmpty else { return nil }
        switch self {
        case .clock:
            return parseDuration(t)
        case .seconds:
            if t.contains(":") { return parseDuration(t) }
            return Double(t.trimmingCharacters(in: .letters)).map { Int($0.rounded()) }
        case .hours:
            return Double(t.trimmingCharacters(in: .letters)).map { Int(($0 * 3600).rounded()) }
        }
    }

    /// Text shown in summaries, e.g. "0:45", "28 s", "16 h".
    func display(_ s: Int) -> String {
        switch self {
        case .clock: formatDuration(s)
        case .seconds: s < 60 ? "\(s) s" : formatDuration(s)
        case .hours: "\((Double(s) / 3600).clean) h"
        }
    }
}
