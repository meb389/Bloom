import Foundation

// MARK: - What went wrong

/// What a disappointing cup tasted like. Read from the flavor sliders, or asked when they're empty.
enum DialInProblem: String, CaseIterable, Identifiable {
    case sour, bitter, weak, heavy

    var id: String { rawValue }

    /// The quick question's answers.
    var label: String {
        switch self {
        case .sour: "Sour or sharp"
        case .bitter: "Bitter or harsh"
        case .weak: "Weak or watery"
        case .heavy: "Heavy or muddy"
        }
    }

    var symbol: String {
        switch self {
        case .sour: "bolt"
        case .bitter: "flame"
        case .weak: "drop"
        case .heavy: "scalemass"
        }
    }

    /// e.g. "Tasted sour, so it was likely under-extracted."
    var diagnosis: String {
        switch self {
        case .sour: "Sour or sharp usually means the coffee was under-extracted."
        case .bitter: "Bitter or harsh usually means the coffee was over-extracted."
        case .weak: "Weak or watery usually means too little coffee for the water."
        case .heavy: "Heavy or muddy usually means too much coffee for the water."
        }
    }
}

// MARK: - The change to try

/// One change to try on the next brew. Grind changes are "finer" or "coarser" without a number,
/// since grind settings are free text and grinders count in different directions.
enum DialInChange: Equatable {
    case grind(finer: Bool)
    case temp(from: Double, to: Double)
    case dose(from: Double, to: Double)        // water stays the same
    case yield(from: Double, to: Double)       // espresso: shot weight; dose stays the same
    case steep(from: Int, to: Int)             // cold brew steep, in seconds
    case mokaHeat                               // take it off the heat sooner
    case shorterContact                         // siphon: shorter time before drawdown

    /// Stored on brews as text: e.g. "grind:finer", "temp:92:94".
    var raw: String {
        switch self {
        case .grind(let finer): "grind:\(finer ? "finer" : "coarser")"
        case .temp(let a, let b): "temp:\(a.clean):\(b.clean)"
        case .dose(let a, let b): "dose:\(a.clean):\(b.clean)"
        case .yield(let a, let b): "yield:\(a.clean):\(b.clean)"
        case .steep(let a, let b): "steep:\(a):\(b)"
        case .mokaHeat: "moka-heat"
        case .shorterContact: "shorter-contact"
        }
    }

    init?(raw: String) {
        let parts = raw.split(separator: ":").map(String.init)
        func num(_ i: Int) -> Double? { i < parts.count ? Double(parts[i]) : nil }
        switch parts.first {
        case "grind": self = .grind(finer: parts.count > 1 && parts[1] == "finer")
        case "temp": guard let a = num(1), let b = num(2) else { return nil }; self = .temp(from: a, to: b)
        case "dose": guard let a = num(1), let b = num(2) else { return nil }; self = .dose(from: a, to: b)
        case "yield": guard let a = num(1), let b = num(2) else { return nil }; self = .yield(from: a, to: b)
        case "steep": guard let a = num(1), let b = num(2) else { return nil }; self = .steep(from: Int(a), to: Int(b))
        case "moka-heat": self = .mokaHeat
        case "shorter-contact": self = .shorterContact
        default: return nil
        }
    }

    /// Which way the change goes, without its numbers. Used to learn which changes helped before.
    var kind: String {
        switch self {
        case .grind(let finer): finer ? "finer" : "coarser"
        case .temp(let a, let b): b > a ? "hotter" : "cooler"
        case .dose(let a, let b): b > a ? "more-coffee" : "less-coffee"
        case .yield(let a, let b): b > a ? "longer-shot" : "shorter-shot"
        case .steep(let a, let b): b > a ? "longer-steep" : "shorter-steep"
        case .mokaHeat: "moka-heat"
        case .shorterContact: "shorter-contact"
        }
    }

    /// e.g. "Grind a little finer", "Raise the water to 94°C".
    var instruction: String {
        switch self {
        case .grind(let finer): finer ? "Grind a little finer" : "Grind a little coarser"
        case .temp(let a, let b): "\(b > a ? "Raise" : "Lower") the water to \(b.clean)°C (from \(a.clean)°C)"
        case .dose(let a, let b): "Use \(b.clean) g of coffee (from \(a.clean) g)"
        case .yield(let a, let b): "Stop the shot at \(b.clean) g (from \(a.clean) g)"
        case .steep(let a, let b): "Steep for \(Self.hours(b)) (from \(Self.hours(a)))"
        case .mokaHeat: "Take the pot off the heat as soon as it starts to sputter"
        case .shorterContact: "Start the drawdown about 15 seconds sooner"
        }
    }

    /// Short past-tense label for results, e.g. "A finer grind".
    var label: String {
        switch self {
        case .grind(let finer): finer ? "A finer grind" : "A coarser grind"
        case .temp(_, let b): "Water at \(b.clean)°C"
        case .dose(_, let b): "\(b.clean) g of coffee"
        case .yield(_, let b): "A \(b.clean) g shot"
        case .steep(_, let b): "A \(Self.hours(b)) steep"
        case .mokaHeat: "Taking it off the heat sooner"
        case .shorterContact: "A shorter brew"
        }
    }

    /// Whether "Brew again with this change" can fill the change in. Grind and technique changes are
    /// shown as a reminder instead.
    var fillsIn: Bool {
        switch self {
        case .temp, .dose, .yield, .steep: true
        default: false
        }
    }

    func apply(to draft: inout BrewDraft) {
        switch self {
        case .temp(let a, let b):
            let delta = b - a
            var s = draft.schedule
            var changed = false
            if let t = s.bloom.temp { s.bloom.temp = t + delta; changed = true }
            for i in s.pulses.indices { if let t = s.pulses[i].temp { s.pulses[i].temp = t + delta; changed = true } }
            if !changed { s.bloom.temp = b }
            draft.schedule = s
        case .dose(_, let b):
            draft.dose = b
        case .yield(_, let b):
            draft.water = b
        case .steep(_, let b):
            draft.totalSeconds = b
            if draft.style == .coldBrew, draft.schedule.bloom.seconds != nil { draft.schedule.bloom.seconds = b }
        default:
            break
        }
    }

    private static func hours(_ seconds: Int) -> String {
        let h = Double(seconds) / 3600
        return h == h.rounded() ? "\(Int(h)) h" : String(format: "%.1f h", h)
    }
}

/// One suggestion for the next brew, and why.
struct DialInAdvice: Equatable {
    let problem: DialInProblem
    let change: DialInChange
    let why: String
}

// MARK: - Rules

enum DialIn {
    /// Below this, the app offers the helper after saving.
    static let lowRating = 3.5

    static func shouldOffer(after brew: Brew) -> Bool { brew.stars > 0 && brew.stars < lowRating }

    /// What went wrong, from the flavor sliders (1–5). Nil when they're empty or point both ways:
    /// then the helper asks.
    static func diagnose(_ brew: Brew) -> DialInProblem? {
        guard brew.hasProfile else { return nil }
        let sour = brew.acidity >= 4 && brew.bitterness <= 3 && brew.sweetness <= 3
        let bitter = brew.bitterness >= 4 && brew.acidity <= 3
        if sour && !bitter { return .sour }
        if bitter && !sour { return .bitter }
        if sour || bitter { return nil }
        if brew.body >= 1, brew.body <= 2, brew.acidity <= 3 { return .weak }
        if brew.body >= 5 || (brew.body == 4 && brew.sweetness > 0 && brew.sweetness <= 2) { return .heavy }
        return nil
    }

    /// One change to try next. `history` is the other brews of the same bean: a change that raised
    /// their rating before goes first, and one that lowered it goes last.
    static func advice(for brew: Brew, problem: DialInProblem, history: [Brew] = []) -> DialInAdvice? {
        let candidates = changes(for: brew, problem: problem)
        guard !candidates.isEmpty else { return nil }

        var helped: [String: (from: Double, to: Double)] = [:]
        var hurt: Set<String> = []
        for b in history where b !== brew && b.stars > 0 && b.dialInFromRating > 0 {
            guard let change = DialInChange(raw: b.dialInApplied) else { continue }
            if b.stars > b.dialInFromRating {
                if (helped[change.kind].map { b.stars - b.dialInFromRating > $0.to - $0.from }) ?? true {
                    helped[change.kind] = (b.dialInFromRating, b.stars)
                }
            } else if b.stars < b.dialInFromRating {
                hurt.insert(change.kind)
            }
        }

        let ranked = candidates.enumerated().sorted { x, y in
            func score(_ c: (change: DialInChange, why: String)) -> Int {
                helped[c.change.kind] != nil ? 0 : hurt.contains(c.change.kind) ? 2 : 1
            }
            let (a, b) = (score(x.element), score(y.element))
            return a == b ? x.offset < y.offset : a < b
        }
        let pick = ranked[0].element
        var why = pick.why
        if let h = helped[pick.change.kind] {
            why += " Last time, \(pick.change.label.lowercasedFirst) took this bean from \(h.from.starText) to \(h.to.starText)."
        }
        return DialInAdvice(problem: problem, change: pick.change, why: why)
    }

    /// Candidate changes, most likely to help first.
    private static func changes(for brew: Brew, problem: DialInProblem) -> [(change: DialInChange, why: String)] {
        let style = brew.style
        let method = brew.method.lowercased()
        let immersion = method.contains("press") || method.contains("aeropress") || method.contains("immersion")
        let temp = brew.schedule.leadTemp ?? brew.waterTemp
        let ratio = brew.ratio
        var out: [(DialInChange, String)] = []

        func add(_ c: DialInChange?, _ why: String) { if let c { out.append((c, why)) } }
        func hotter() -> DialInChange? {
            guard let t = temp, t < 96 else { return nil }
            return .temp(from: t, to: min(96, t + 2))
        }
        func cooler() -> DialInChange? {
            guard let t = temp, t > 86 else { return nil }
            return .temp(from: t, to: max(86, t - 2))
        }
        /// Moves the ratio about one step (e.g. 1:17 → 1:16), keeping the water.
        func dose(tighter: Bool) -> DialInChange? {
            guard let d = brew.dose, let w = brew.water, let r = ratio, r > 2 else { return nil }
            let target = tighter ? r - 1 : r + 1
            var new = (w / target * 2).rounded() / 2   // nearest 0.5 g
            if new == d { new = d + (tighter ? 0.5 : -0.5) }
            return .dose(from: d, to: new)
        }

        switch style {
        case .espresso:
            let time = brew.brewSeconds
            switch problem {
            case .sour:
                add(.grind(finer: true), time.map { $0 < 25 ? "The shot ran in \($0) s. A finer grind slows it toward 25–35 s and pulls more sweetness." : "A finer grind slows the shot and extracts more." } ?? "A finer grind slows the shot and extracts more. Aim for about 25–35 seconds.")
                add(hotter(), "Hotter water extracts more from the same grind.")
            case .bitter:
                add(.grind(finer: false), time.map { $0 > 35 ? "The shot ran \($0) s. A coarser grind speeds it toward 25–35 s." : "A coarser grind speeds the shot up and extracts less." } ?? "A coarser grind speeds the shot up and extracts less. Aim for about 25–35 seconds.")
                add(cooler(), "Cooler water extracts less of the harsh compounds.")
            case .weak:
                if let d = brew.dose, let w = brew.water, d > 0, w / d > 1.6 {
                    add(.yield(from: w, to: ((max(1.5, w / d - 0.5) * d)).rounded()), "A shorter shot is more concentrated.")
                }
                add(.grind(finer: true), "A finer grind gives a thicker, stronger shot.")
            case .heavy:
                if let d = brew.dose, let w = brew.water, d > 0 {
                    add(.yield(from: w, to: ((min(3, w / d + 0.5)) * d).rounded()), "A longer shot is lighter and clearer.")
                }
                add(.grind(finer: false), "A coarser grind gives a lighter shot.")
            }

        case .coldBrew:
            let steep = brew.brewSeconds ?? brew.schedule.bloom.seconds
            switch problem {
            case .sour, .weak:
                if let s = steep, s < 24 * 3600 { add(.steep(from: s, to: min(24 * 3600, s + 2 * 3600)), "A longer steep extracts more body and sweetness.") }
                add(dose(tighter: true), "More coffee makes a stronger concentrate.")
                add(.grind(finer: true), "A finer grind extracts more in the same time.")
            case .bitter:
                if let s = steep, s > 8 * 3600 { add(.steep(from: s, to: s - 2 * 3600), "A shorter steep pulls out less bitterness.") }
                add(.grind(finer: false), "A coarser grind extracts less.")
            case .heavy:
                add(dose(tighter: false), "Less coffee gives a cleaner, lighter cup.")
                add(.grind(finer: false), "A coarser grind leaves less sediment.")
            }

        case .moka:
            switch problem {
            case .sour, .weak:
                add(.grind(finer: true), "A finer grind extracts more as the water passes through.")
            case .bitter:
                add(.mokaHeat, "The last, sputtering part of a moka brew is the most bitter.")
                add(.grind(finer: false), "A coarser grind extracts less.")
            case .heavy:
                add(.grind(finer: false), "A coarser grind gives a cleaner cup with less sediment.")
            }

        case .siphon:
            switch problem {
            case .sour:
                add(.grind(finer: true), "A finer grind extracts more in the same brew time.")
                add(hotter(), "Hotter water extracts more.")
            case .bitter:
                add(.shorterContact, "Less time in contact with the coffee pulls out less bitterness.")
                add(.grind(finer: false), "A coarser grind extracts less.")
            case .weak:
                add(dose(tighter: true), "More coffee for the same water makes a stronger cup.")
            case .heavy:
                add(dose(tighter: false), "Less coffee for the same water makes a lighter cup.")
            }

        case .pulses:
            switch problem {
            case .sour:
                if let t = temp, t <= 93 { add(hotter(), "Hotter water extracts more, which tames sourness.") }
                add(.grind(finer: true), "A finer grind extracts more, which tames sourness\(immersion ? "" : " and slows the drawdown").")
                add(hotter(), "Hotter water extracts more, which tames sourness.")
            case .bitter:
                if let t = temp, t >= 94 { add(cooler(), "Cooler water extracts less of the bitter compounds.") }
                add(.grind(finer: false), "A coarser grind extracts less\(immersion ? "" : " and speeds up the drawdown").")
                add(cooler(), "Cooler water extracts less of the bitter compounds.")
            case .weak:
                add(dose(tighter: true), "More coffee for the same water makes a stronger cup.")
                add(.grind(finer: true), "A finer grind extracts more for a fuller cup.")
            case .heavy:
                if immersion { add(.grind(finer: false), "A coarser grind leaves less silt in the cup.") }
                add(dose(tighter: false), "Less coffee for the same water makes a lighter cup.")
                add(.grind(finer: false), "A coarser grind gives a cleaner cup.")
            }
        }

        // Drop repeats (e.g. "hotter" listed twice), keeping the first.
        var seen: Set<String> = []
        return out.filter { seen.insert($0.0.raw).inserted }
    }
}

// MARK: - Results

extension Brew {
    /// The change this brew was made with, if it came from the dial-in helper.
    var appliedDialIn: DialInChange? { DialInChange(raw: dialInApplied) }

    /// e.g. "A finer grind took this from 3.0★ to 4.5★". Nil until the brew is rated.
    var dialInResult: String? {
        guard let change = appliedDialIn, dialInFromRating > 0, stars > 0 else { return nil }
        let from = dialInFromRating.starText, to = stars.starText
        if stars > dialInFromRating { return "\(change.label) took this from \(from) to \(to)." }
        if stars < dialInFromRating { return "\(change.label) took this from \(from) to \(to). Try a different change next." }
        return "\(change.label) kept this at \(to)."
    }

    /// The next-brew tip saved by the dial-in helper.
    var savedDialInTip: DialInChange? { DialInChange(raw: dialInTip) }
}

extension Double {
    /// "3.5★"
    var starText: String { String(format: "%.1f★", self) }
}

extension String {
    var lowercasedFirst: String { prefix(1).lowercased() + dropFirst() }
}
