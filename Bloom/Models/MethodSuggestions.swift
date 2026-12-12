import Foundation

/// A way to brew a bean, with starting settings and a one-line reason.
struct MethodSuggestion: Identifiable, Equatable {
    var id: String { method }
    let method: String
    let reason: String
    /// True for a method the user hasn't logged yet ("You could also try…").
    let isNew: Bool
    var dose: Double?
    var water: Double?
    var temp: Double?
    var seconds: Int?
    var grinder = ""
    var grindSetting = ""
    var schedule = PourSchedule()

    var style: BrewStyle { BrewStyle.forMethod(method) }

    /// e.g. "15 g · 1:16.7 · 94°C · 3:00"
    var summary: String {
        var parts: [String] = []
        if let dose { parts.append("\(dose.clean) g") }
        if let dose, let water, dose > 0 { parts.append("1:\(String(format: "%.1f", water / dose))") }
        if let temp { parts.append("\(temp.clean)°C") }
        if let seconds, seconds > 0 { parts.append(style.totalEntry.display(seconds)) }
        return parts.joined(separator: " · ")
    }

    func apply(to draft: inout BrewDraft) {
        draft.recipe = nil
        draft.method = method
        draft.dose = dose; draft.water = water
        draft.grinder = grinder; draft.grindSetting = grindSetting
        var s = schedule
        if s.isEmpty, let temp { s.bloom.temp = temp }
        draft.schedule = s
        draft.totalSeconds = seconds
    }
}

/// Suggests methods for a bean from the user's own history and a few rules of thumb. Runs on the device.
///
/// Only methods the user has logged before are suggested, since the app doesn't know what gear they own.
/// Someone who has only used one method also gets one general pick to try.
enum MethodSuggestions {
    static let maxShown = 3

    static func forBean(_ bean: Bean, allBrews: [Brew]) -> [MethodSuggestion] {
        // Methods the user has logged, by their usual spelling.
        var spelling: [String: String] = [:]
        var counts: [String: Int] = [:]
        for b in allBrews {
            let m = b.method.trimmed
            guard !m.isEmpty else { continue }
            let key = m.lowercased()
            counts[key, default: 0] += 1
            if spelling[key] == nil { spelling[key] = m }
        }

        var out: [(MethodSuggestion, Double)] = []
        for (key, method) in spelling {
            let ofMethod = allBrews.filter { $0.method.trimmed.lowercased() == key }
            out.append(suggest(method: method, bean: bean, brews: ofMethod, allBrews: allBrews, count: counts[key] ?? 0))
        }
        var shown = out.sorted { $0.1 > $1.1 }.prefix(maxShown).map(\.0)

        // One method so far (or none): add the best general fit they haven't tried.
        if spelling.count <= 1, let pick = generalPick(for: bean, excluding: Set(spelling.keys), allBrews: allBrews) {
            shown.append(pick)
        }
        return shown
    }

    // MARK: Scoring a method the user has used

    private static func suggest(method: String, bean: Bean, brews: [Brew], allBrews: [Brew], count: Int) -> (MethodSuggestion, Double) {
        let rated = brews.filter { $0.stars > 0 }
        let thisBean = rated.filter { $0.bean === bean }
        let similar = rated.filter { $0.bean !== bean && similarity($0.bean, bean) > 0 }
        let fit = ruleFit(method: method, bean: bean)
        let aging = Freshness.methodFit(method, bean: bean, brews: allBrews)

        // Score: your ratings where they exist (this bean counts most), nudged by the rules of thumb.
        var weighted = 0.0, weights = 0.0
        for b in thisBean { weighted += b.stars * 3; weights += 3 }
        for b in similar { let w = Double(similarity(b.bean, bean)); weighted += b.stars * w; weights += w }
        let base = weights > 0 ? weighted / weights : (rated.isEmpty ? 3.0 : average(rated) - 0.3)
        let score = base + fit.bonus + aging.bonus + min(0.2, Double(count) * 0.02)

        // Settings from your best brew of this bean, then of similar beans, then any bean.
        let template = thisBean.max(by: rank) ?? similar.max(by: rank) ?? rated.max(by: rank)
            ?? brews.max { $0.date < $1.date }

        let reason: String
        if let line = aging.line, abs(aging.bonus) >= 0.15 {
            // The bag's age matters more right now than past ratings.
            reason = line
        } else if let best = thisBean.max(by: rank) {
            reason = "Your best brew of this bean so far: \(best.stars.starText)"
        } else if !similar.isEmpty, let label = similarLabel(bean) {
            reason = "Your \(label) average \(average(similar).starText) as \(method)"
        } else if let line = fit.line {
            reason = line
        } else if !rated.isEmpty {
            reason = "One of your usual methods, averaging \(average(rated).starText)"
        } else {
            reason = "One of your usual methods"
        }

        var s = MethodSuggestion(method: method, reason: reason, isNew: false)
        if let t = template {
            s.dose = t.dose; s.water = t.water; s.temp = t.schedule.leadTemp ?? t.waterTemp
            s.seconds = t.brewSeconds; s.grinder = t.grinder; s.grindSetting = t.grindSetting
            s.schedule = t.schedule
        }
        if s.dose == nil && s.water == nil && s.temp == nil, let d = defaults(method, bean: bean) {
            s.dose = d.dose; s.water = d.water; s.temp = d.temp; s.seconds = d.seconds
        }
        return (s, score)
    }

    private static func rank(_ a: Brew, _ b: Brew) -> Bool {
        a.stars == b.stars ? a.date < b.date : a.stars < b.stars
    }

    private static func average(_ brews: [Brew]) -> Double {
        brews.isEmpty ? 0 : brews.map(\.stars).reduce(0, +) / Double(brews.count)
    }

    // MARK: Similar beans

    private static func norm(_ s: String) -> String { s.trimmed.lowercased() }

    /// 0–3: shared process, roast level and origin.
    static func similarity(_ a: Bean?, _ b: Bean) -> Int {
        guard let a else { return 0 }
        var n = 0
        if !norm(a.process).isEmpty, norm(a.process) == norm(b.process) { n += 1 }
        if !norm(a.roastLevel).isEmpty, norm(a.roastLevel) == norm(b.roastLevel) { n += 1 }
        if !norm(a.origin).isEmpty, norm(a.origin) == norm(b.origin) { n += 1 }
        return n
    }

    /// e.g. "light, washed coffees"
    private static func similarLabel(_ bean: Bean) -> String? {
        let parts = [bean.roastLevel, bean.process].map { $0.trimmed.lowercased() }.filter { !$0.isEmpty }
        if !parts.isEmpty { return parts.joined(separator: ", ") + " coffees" }
        if !bean.origin.trimmed.isEmpty { return "\(bean.origin.trimmed) coffees" }
        return nil
    }

    // MARK: Rules of thumb

    enum Roast { case light, medium, dark, unknown }

    static func roast(_ bean: Bean) -> Roast {
        let r = norm(bean.roastLevel)
        if r.isEmpty { return .unknown }
        if r.contains("dark") { return .dark }
        if r.contains("light") { return .light }
        return .medium
    }

    enum MethodFamily { case pourOver, espresso, immersion, aeropress, moka, coldBrew, siphon }

    static func family(_ method: String) -> MethodFamily {
        let m = method.lowercased()
        if m.contains("espresso") { return .espresso }
        if m.contains("moka") { return .moka }
        if m.contains("cold") { return .coldBrew }
        if m.contains("siphon") || m.contains("syphon") || m.contains("vacuum") { return .siphon }
        if m.contains("aeropress") { return .aeropress }
        if m.contains("french") || m.contains("press") || m.contains("clever") || m.contains("immersion") { return .immersion }
        return .pourOver
    }

    /// How well a method suits the bean in general, and a line explaining it when it fits well.
    private static func ruleFit(method: String, bean: Bean) -> (bonus: Double, line: String?) {
        let r = roast(bean)
        let p = norm(bean.process)
        let washed = p.contains("wash")
        let fruity = p.contains("natural") || p.contains("honey") || p.contains("anaerobic") || p.contains("experimental")
        let what = similarLabel(bean).map { $0.prefix(1).uppercased() + $0.dropFirst() } ?? "These beans"

        switch (family(method), r) {
        case (.pourOver, .light), (.siphon, .light):
            return (0.3, washed ? "\(what) often shine as \(article(method)) \(method), at a higher temperature" : "Light roasts often shine as \(article(method)) \(method)")
        case (.espresso, .dark), (.espresso, .medium), (.moka, .dark), (.moka, .medium):
            return (0.3, "\(r == .dark ? "Darker" : "Medium") roasts often suit \(method), at a slightly lower temperature")
        case (.immersion, .dark):
            return (0.3, "Darker roasts make a rich, round \(method)")
        case (.aeropress, _) where fruity, (.immersion, _) where fruity, (.coldBrew, _) where fruity:
            return (0.25, "\(p.capitalized) coffees can really shine in \(article(method)) \(method)")
        case (.espresso, .light):
            return (-0.2, nil)
        case (.pourOver, .dark):
            return (-0.1, nil)
        default:
            return (0, nil)
        }
    }

    private static func article(_ word: String) -> String {
        guard let c = word.lowercased().first else { return "a" }
        return "aeiou".contains(c) ? "an" : "a"
    }

    /// The best general fit among the standard methods the user hasn't logged.
    private static func generalPick(for bean: Bean, excluding used: Set<String>, allBrews: [Brew]) -> MethodSuggestion? {
        let candidates = Suggestions.methods.filter { !used.contains($0.lowercased()) }
        let best = candidates
            .map { method -> (String, (bonus: Double, line: String?)) in
                // The bag's age first, when it has something to say; otherwise the general fit.
                let fit = ruleFit(method: method, bean: bean)
                let aging = Freshness.methodFit(method, bean: bean, brews: allBrews)
                let line = aging.bonus >= 0.15 ? aging.line : fit.line
                return (method, (fit.bonus + aging.bonus, line))
            }
            .filter { $0.1.line != nil }
            .max { $0.1.bonus < $1.1.bonus }
        let method = best?.0 ?? (roast(bean) == .dark ? "French Press" : "Pour Over")
        guard !used.contains(method.lowercased()) else { return nil }
        let line = best?.1.line ?? "A good everyday way to get to know new beans"
        let agingLine = line.hasPrefix("Day ") || line.hasPrefix("Roasted")
        var s = MethodSuggestion(method: method, reason: agingLine ? line : "You could also try: " + line.lowercasedFirst, isNew: true)
        if let d = defaults(method, bean: bean) {
            s.dose = d.dose; s.water = d.water; s.temp = d.temp; s.seconds = d.seconds
        }
        return s
    }

    /// Common starting points, a little cooler for darker roasts.
    private static func defaults(_ method: String, bean: Bean) -> (dose: Double, water: Double, temp: Double?, seconds: Int)? {
        let darker = roast(bean) == .dark ? -3.0 : roast(bean) == .light ? 1.0 : 0
        func t(_ base: Double) -> Double { min(96, base + darker) }
        switch family(method) {
        case .pourOver:
            return method.lowercased().contains("chemex") ? (30, 500, t(94), 270) : (15, 250, t(94), 180)
        case .espresso: return (18, 36, t(93), 28)
        case .aeropress: return (15, 230, t(90), 120)
        case .immersion: return (30, 500, t(94), 240)
        case .moka: return (18, 180, nil, 300)
        case .coldBrew: return (100, 1000, nil, 16 * 3600)
        case .siphon: return (25, 375, t(92), 120)
        }
    }
}
