import Foundation

/// How fresh a bag is for a way of brewing, worked out from its roast date. Starts from general
/// rules of thumb, and switches to the user's own best window once their ratings clearly show one.
/// Runs on the device.
enum Freshness {
    /// `early` sits between the end of resting and the start of the user's own best window.
    enum Stage { case resting, early, peak, fading, stale }

    /// Ways of brewing that age differently. Espresso wants more rest than filter; cold brew is forgiving.
    enum Kind: CaseIterable {
        case filter, espresso, coldBrew

        var label: String {
            switch self {
            case .filter: "filter"
            case .espresso: "espresso"
            case .coldBrew: "cold brew"
            }
        }
    }

    static func kind(for method: String) -> Kind {
        switch MethodSuggestions.family(method) {
        case .espresso: .espresso
        case .coldBrew: .coldBrew
        default: .filter
        }
    }

    // MARK: Days off roast

    /// Whole days from the roast date to `date`. nil without a roast date, or before it.
    static func days(_ bean: Bean, on date: Date = .now) -> Int? {
        guard let roast = bean.roastDate else { return nil }
        let cal = Calendar.current
        guard let d = cal.dateComponents([.day], from: cal.startOfDay(for: roast), to: cal.startOfDay(for: date)).day,
              d >= 0 else { return nil }
        return d
    }

    /// Days off roast when a brew was made. Brews from an earlier bag (before "Start a new bag")
    /// don't count, since the roast date belongs to the current bag.
    static func days(of brew: Brew) -> Int? {
        guard let bean = brew.bean else { return nil }
        if let start = bean.bagStartedAt, brew.date < start { return nil }
        return days(bean, on: brew.date)
    }

    // MARK: Windows

    struct Window: Equatable {
        /// Before this day the coffee is still resting (a rule of thumb, never learned).
        var restUntil: Int
        /// The best days off roast.
        var peak: ClosedRange<Int>
        /// After this day the coffee counts as old.
        var fadeUntil: Int
        /// True when the peak comes from the user's own ratings.
        var learned: Bool

        func stage(_ day: Int) -> Stage {
            if day < restUntil { return .resting }
            if day < peak.lowerBound { return .early }
            if day <= peak.upperBound { return .peak }
            if day <= fadeUntil { return .fading }
            return .stale
        }
    }

    /// Rules of thumb. Darker roasts peak and fade sooner; espresso wants more rest than filter.
    static func generalWindow(_ kind: Kind, roast: MethodSuggestions.Roast) -> Window {
        switch (kind, roast) {
        case (.espresso, .light): Window(restUntil: 10, peak: 10...35, fadeUntil: 50, learned: false)
        case (.espresso, .dark): Window(restUntil: 5, peak: 5...21, fadeUntil: 35, learned: false)
        case (.espresso, _): Window(restUntil: 7, peak: 7...28, fadeUntil: 42, learned: false)
        case (.filter, .light): Window(restUntil: 5, peak: 5...25, fadeUntil: 40, learned: false)
        case (.filter, .dark): Window(restUntil: 2, peak: 2...14, fadeUntil: 28, learned: false)
        case (.filter, _): Window(restUntil: 3, peak: 3...21, fadeUntil: 35, learned: false)
        case (.coldBrew, _): Window(restUntil: 2, peak: 2...60, fadeUntil: 90, learned: false)
        }
    }

    /// The window to use for these beans: the user's own when their ratings show one, otherwise the general one.
    static func window(_ kind: Kind, bean: Bean, brews: [Brew]) -> Window {
        let general = generalWindow(kind, roast: MethodSuggestions.roast(bean))
        guard let learned = learnedPeak(kind, brews: brews) else { return general }
        return Window(restUntil: min(general.restUntil, learned.days.lowerBound), peak: learned.days,
                      fadeUntil: max(general.fadeUntil, learned.days.upperBound + 14), learned: true)
    }

    // MARK: Learning from ratings

    static let minLearnedBrews = 6
    static let minLearnedBeans = 3

    struct LearnedPeak: Equatable {
        var days: ClosedRange<Int>
        var average: Double
        var overall: Double
        /// Average of the brews outside the window. nil when every brew falls inside it.
        var outside: Double?
        /// The methods behind it, most brewed first, as the user spells them.
        var methods: [String]
    }

    /// The days off roast where the user's ratings for this kind of brewing peak, when the data clearly shows it:
    /// enough dated, rated brews across several beans, and a stretch rating well above their average.
    static func learnedPeak(_ kind: Kind, brews: [Brew]) -> LearnedPeak? {
        let dated: [(day: Int, stars: Double, bean: ObjectIdentifier, method: String)] = brews.compactMap { b in
            guard b.stars > 0, Self.kind(for: b.method) == kind, let bean = b.bean, let d = days(of: b) else { return nil }
            return (d, b.stars, ObjectIdentifier(bean), b.method.trimmed)
        }
        guard dated.count >= minLearnedBrews, Set(dated.map(\.bean)).count >= minLearnedBeans else { return nil }
        let overall = average(dated.map(\.stars))

        // Week-long bands: days 0–6, 7–13, … with 35+ as the last.
        let lastBand = 5
        let bands = Dictionary(grouping: dated) { min($0.day / 7, lastBand) }
        let avgs = bands.mapValues { average($0.map(\.stars)) }
        guard let best = bands.filter({ $0.value.count >= 2 }).keys.max(by: { avgs[$0]! < avgs[$1]! }),
              let bestAvg = avgs[best], bestAvg >= overall + 0.3 else { return nil }

        // Widen into neighbouring weeks that rate nearly as well.
        var lo = best, hi = best
        while let a = avgs[lo - 1], a >= bestAvg - 0.3 { lo -= 1 }
        while hi < lastBand, let a = avgs[hi + 1], a >= bestAvg - 0.3 { hi += 1 }
        let isInside = { (d: Int) in (lo...hi).contains(min(d / 7, lastBand)) }
        let inside = dated.filter { isInside($0.day) }
        let others = dated.filter { !isInside($0.day) }
        let upper = hi == lastBand ? hi * 7 + 14 : hi * 7 + 6

        var counts: [String: Int] = [:], spelling: [String: String] = [:]
        for d in dated where !d.method.isEmpty {
            counts[d.method.lowercased(), default: 0] += 1
            spelling[d.method.lowercased()] = spelling[d.method.lowercased()] ?? d.method
        }
        let methods = counts.sorted { $0.value > $1.value }.compactMap { spelling[$0.key] }
        return LearnedPeak(days: (lo * 7)...upper, average: average(inside.map(\.stars)), overall: overall,
                           outside: others.isEmpty ? nil : average(others.map(\.stars)), methods: methods)
    }

    private static func average(_ xs: [Double]) -> Double {
        xs.isEmpty ? 0 : xs.reduce(0, +) / Double(xs.count)
    }

    // MARK: Words

    /// e.g. "Roasted 12 days ago"
    static func dayText(_ day: Int) -> String {
        switch day {
        case 0: "Roasted today"
        case 1: "Roasted yesterday"
        default: "Roasted \(day) days ago"
        }
    }

    /// "in about 4 days", "tomorrow"
    private static func inDays(_ n: Int) -> String { n <= 1 ? "tomorrow" : "in about \(n) days" }

    /// e.g. "ready now, at its best in about 8 days", "still resting, ready in about 4 days"
    static func phrase(_ stage: Stage, day: Int, _ window: Window) -> String {
        switch stage {
        case .resting: "still resting, ready \(inDays(window.restUntil - day))"
        case .early: "ready now, at its best \(inDays(window.peak.lowerBound - day))"
        case .peak: "at its best now"
        case .fading: "past its best, but still good"
        case .stale: "getting old"
        }
    }

    /// What to call a kind of brewing: the methods the user brews that way (up to two, most used first),
    /// e.g. "Pour Over and AeroPress", or "espresso" before they've brewed it.
    static func name(_ kind: Kind, brews: [Brew]) -> String {
        var counts: [String: Int] = [:], spelling: [String: String] = [:]
        for b in brews where self.kind(for: b.method) == kind {
            let m = b.method.trimmed
            guard !m.isEmpty else { continue }
            counts[m.lowercased(), default: 0] += 1
            spelling[m.lowercased()] = spelling[m.lowercased()] ?? m
        }
        let names = counts.sorted { $0.value > $1.value }.prefix(2).compactMap { spelling[$0.key] }
        if names.isEmpty { return kind == .filter ? "filter coffee" : kind.label }
        return names.joined(separator: " and ")
    }

    struct Status {
        var headline: String   // "Roasted 6 days ago"
        var detail: String     // "Pour Over: ready now, at its best in about 8 days. Espresso: still resting, ready in about 4 days."
        var source: String     // "Based on your ratings", "A general guide", or a mix
    }

    /// The freshness card for a bean, covering the ways the user brews (filter coffee if they haven't brewed yet).
    static func status(_ bean: Bean, brews: [Brew], on date: Date = .now) -> Status? {
        guard let day = days(bean, on: date) else { return nil }
        let used = Set(brews.map { kind(for: $0.method) })
        var kinds = Kind.allCases.filter { used.contains($0) && $0 != .coldBrew }
        if kinds.isEmpty { kinds = used.contains(.coldBrew) ? [.coldBrew] : [.filter] }

        let parts = kinds.map { k -> (text: String, stage: Stage, name: String, learned: Bool) in
            let w = window(k, bean: bean, brews: brews)
            return (phrase(w.stage(day), day: day, w), w.stage(day), name(k, brews: brews), w.learned)
        }
        func sentence(_ t: String) -> String { t.prefix(1).uppercased() + t.dropFirst() + "." }
        let detail: String
        if parts.count == 1 || Set(parts.map(\.text)).count == 1 {
            // One way of brewing, or the same advice for each: "At its best now."
            detail = sentence(parts[0].text)
        } else {
            detail = parts.map { "\($0.name): \($0.text)." }.joined(separator: " ")
        }

        let learned = parts.filter(\.learned).map(\.name)
        let general = parts.filter { !$0.learned }.map(\.name)
        let source: String
        if general.isEmpty {
            source = "Based on your ratings"
        } else if learned.isEmpty {
            source = "A general guide"
        } else {
            source = "\(learned.joined(separator: " and ")) timing from your ratings, \(general.joined(separator: " and ")) a general guide"
        }
        return Status(headline: dayText(day), detail: detail, source: source)
    }

    // MARK: Method suggestions

    /// How a bag's age changes a method's fit: a score nudge, and a line when it's worth saying.
    static func methodFit(_ method: String, bean: Bean, brews: [Brew], on date: Date = .now) -> (bonus: Double, line: String?) {
        guard let day = days(bean, on: date) else { return (0, nil) }
        let w = window(kind(for: method), bean: bean, brews: brews)
        let stage = w.stage(day)
        let when = dayText(day)
        switch (stage, MethodSuggestions.family(method)) {
        case (.resting, .espresso):
            return (-0.3, "\(when): \(method) tends to run fast until it's about \(w.restUntil) days old")
        case (.resting, .pourOver), (.resting, .siphon):
            return (-0.1, nil)
        case (.resting, .immersion), (.resting, .aeropress):
            return (0.15, "\(when): \(method) handles very fresh coffee well")
        case (.peak, .coldBrew):
            return (0, nil)
        case (.peak, _):
            return (0.1, w.learned ? "\(when): in your sweet spot for \(method)" : nil)
        case (.fading, .pourOver), (.fading, .siphon):
            return (-0.15, nil)
        case (.fading, .espresso):
            return (-0.1, nil)
        case (.fading, .immersion), (.fading, .aeropress), (.fading, .moka):
            return (0.15, "\(when): \(method) brings out body and sweetness as acidity fades")
        case (.fading, .coldBrew):
            return (0.2, "\(when): cold brew is forgiving of older coffee")
        case (.stale, .coldBrew):
            return (0.4, "\(when): cold brew is forgiving of older coffee")
        case (.stale, .immersion), (.stale, .aeropress), (.stale, .moka):
            return (0.2, "\(when): \(method) brings out body and sweetness as acidity fades")
        case (.stale, _):
            return (-0.3, nil)
        default:
            return (0, nil)
        }
    }

    /// A gentle note for Log a Brew when the chosen method is outside this bag's best window. nil when it's fine.
    static func brewNote(method: String, bean: Bean, brews: [Brew], on date: Date) -> String? {
        let m = method.trimmed
        guard !m.isEmpty, let day = days(bean, on: date) else { return nil }
        let k = kind(for: m)
        let w = window(k, bean: bean, brews: brews)
        let when = dayText(day)
        let yours = w.learned ? " Your best \(name(k, brews: brews)) brews were \(w.peak.lowerBound)–\(w.peak.upperBound) days after roasting." : ""
        switch (w.stage(day), MethodSuggestions.family(m)) {
        case (.resting, .espresso):
            return "\(when): fresh coffee often runs fast and gushes until it's about \(w.restUntil) days old. A finer grind or longer pre-infusion helps.\(yours)"
        case (.resting, .pourOver), (.resting, .siphon):
            return "\(when): still releasing gas. A longer bloom helps it brew evenly.\(yours)"
        case (.fading, .pourOver), (.fading, .siphon):
            return "\(when): acidity and aroma fade from here. A slightly finer grind or hotter water helps.\(yours)"
        case (.fading, .espresso):
            return "\(when): past its best for espresso. A finer grind and shorter ratio help.\(yours)"
        case (.stale, .coldBrew):
            return nil
        case (.stale, _):
            return "\(when): getting old. Cold brew and French press are forgiving of older coffee.\(yours)"
        default:
            return nil
        }
    }
}
