import Foundation

/// One "Recommended for you" line on the Palate tab.
struct PalateRecommendation: Identifiable {
    /// Stable across launches, so "Not for me" can hide it.
    let id: String
    let symbol: String
    let title: String
    let reason: String
    var bean: Bean?
}

/// Works out the Palate tab's recommendations from the user's own rated brews, with simple rules
/// on the device. Shown once "Your ideal cup" unlocks, since it builds on the same loved brews.
enum PalateRecommendations {
    /// Lines shown at a time. The full list is longer, and rotates each time Palate opens.
    static let maxShown = 2
    /// Beans brewed this recently aren't suggested again.
    static let brewAgainAfterDays = 4

    /// Same gate as "Your ideal cup", so early suggestions aren't based on one or two cups.
    static func isUnlocked(_ brews: [Brew]) -> Bool {
        let rated = brews.filter { $0.stars > 0 }
        let beans = Set(rated.compactMap { $0.bean.map(ObjectIdentifier.init) })
        return rated.count >= PalateInsights.minRatedBrews && beans.count >= PalateInsights.minDistinctBeans
    }

    /// The lines to show for this visit: a window of `maxShown` that moves along the full list
    /// with each visit, so opening Palate brings up different suggestions.
    static func rotated(_ all: [PalateRecommendation], visit: Int) -> [PalateRecommendation] {
        guard all.count > maxShown else { return all }
        let start = (visit * maxShown) % all.count
        return (0..<maxShown).map { all[(start + $0) % all.count] }
    }

    /// Every recommendation that applies right now, most useful kinds first.
    static func make(brews: [Brew], beans: [Bean], hidden: Set<String>, now: Date = .now) -> [PalateRecommendation] {
        let rated = brews.filter { $0.stars > 0 }
        let loved = rated.filter { PalateInsights.lovedWeight(rating: $0.stars) > 0 }
        guard !loved.isEmpty else { return [] }

        let traits = lovedTraits(rated)
        var out: [PalateRecommendation] = []
        out += libraryBeans(beans: beans, traits: traits, now: now)
        if let look = lookFor(traits) { out.append(look) }
        out += tweaks(rated)
        out += agingWindows(brews)
        return out.filter { !hidden.contains($0.id) }
    }

    // MARK: What loved brews share

    enum Field: CaseIterable { case process, roastLevel, origin }

    struct Trait {
        var field: Field
        var value: String       // as the user usually spells it
        var share: Double       // of loved weight
        var beans: Int
    }

    private static func value(_ bean: Bean, _ field: Field) -> String {
        switch field {
        case .process: bean.process.trimmed
        case .roastLevel: bean.roastLevel.trimmed
        case .origin: bean.origin.trimmed
        }
    }

    /// A trait needs at least this many rated brews behind it.
    static let minTraitBrews = 2

    /// For each field, the value the user's loved brews share most once dislikes are taken off.
    /// Loved brews add their weight (4.5+ counts double), brews rated under 2 take one off. The value must
    /// still hold half the loved weight, come from at least two beans, rate above the user's average
    /// across all its brews, and have at least `minTraitBrews` rated brews.
    static func lovedTraits(_ rated: [Brew]) -> [Field: Trait] {
        let total = rated.reduce(0) { $0 + PalateInsights.lovedWeight(rating: $1.stars) }
        guard total > 0, !rated.isEmpty else { return [:] }
        let overall = rated.reduce(0) { $0 + $1.stars } / Double(rated.count)

        var out: [Field: Trait] = [:]
        for field in Field.allCases {
            var net: [String: Double] = [:], spelling: [String: String] = [:]
            var lovedBeans: [String: Set<ObjectIdentifier>] = [:], ratings: [String: [Double]] = [:]
            for b in rated {
                guard let bean = b.bean else { continue }
                let v = value(bean, field)
                guard !v.isEmpty else { continue }
                let key = v.lowercased()
                let loved = PalateInsights.lovedWeight(rating: b.stars)
                net[key, default: 0] += loved - (PalateInsights.isDisliked(rating: b.stars) ? 1 : 0)
                spelling[key] = spelling[key] ?? v
                ratings[key, default: []].append(b.stars)
                if loved > 0 { lovedBeans[key, default: []].insert(ObjectIdentifier(bean)) }
            }
            let qualifying = net.filter { key, score in
                let r = ratings[key] ?? []
                return score / total >= 0.5
                    && (lovedBeans[key]?.count ?? 0) >= 2
                    && r.count >= minTraitBrews
                    && r.reduce(0, +) / Double(r.count) > overall
            }
            guard let top = qualifying.max(by: { $0.value < $1.value }) else { continue }
            out[field] = Trait(field: field, value: spelling[top.key]!, share: top.value / total,
                               beans: lovedBeans[top.key]?.count ?? 0)
        }
        return out
    }

    /// e.g. "washed, light-roast coffees from Ethiopia"
    private static func describe(_ traits: [Field: Trait]) -> String? {
        var words: [String] = []
        if let p = traits[.process] { words.append(p.value.lowercased()) }
        if let r = traits[.roastLevel] { words.append(r.value.lowercased() + "-roast") }
        var phrase = words.joined(separator: ", ")
        if let o = traits[.origin] {
            phrase += phrase.isEmpty ? "coffees from \(o.value)" : " coffees from \(o.value)"
        } else if !phrase.isEmpty {
            phrase += " coffees"
        }
        return phrase.isEmpty ? nil : phrase
    }

    // MARK: Beans already in the library

    private static func beanKey(_ bean: Bean) -> String {
        "\(bean.name.trimmed.lowercased())|\(bean.roaster.trimmed.lowercased())|\(bean.origin.trimmed.lowercased())"
    }

    /// Beans on the shelf that match what the user loves but haven't been rated (best match first),
    /// then highly rated beans that haven't been brewed lately (up to three of each).
    private static func libraryBeans(beans: [Bean], traits: [Field: Trait], now: Date) -> [PalateRecommendation] {
        let shelf = beans.filter { !$0.isFinished }
        var out: [PalateRecommendation] = []

        // Not rated yet, but shares the traits of the user's best cups.
        let untried = shelf.filter { $0.ratedBrews.isEmpty }.compactMap { bean -> (Bean, [Field], Double)? in
            let matched = Field.allCases.filter { f in
                traits[f].map { $0.value.lowercased() == value(bean, f).lowercased() } ?? false
            }
            guard !matched.isEmpty else { return nil }
            return (bean, matched, matched.reduce(0) { $0 + (traits[$1]?.share ?? 0) })
        }
        .sorted { $0.2 > $1.2 }
        .prefix(3)
        for (bean, matched, _) in untried {
            let like = describe(traits.filter { matched.contains($0.key) }) ?? "coffees"
            out.append(.init(id: "try:" + beanKey(bean), symbol: "sparkles",
                             title: "Brew \(bean.displayName) next",
                             reason: "Like your best cups: \(like). Not rated yet.",
                             bean: bean))
        }

        // Rated well, not brewed lately.
        let again = shelf.compactMap { bean -> (Bean, Double, Int)? in
            guard let avg = bean.averageRating, avg >= 4.0, let last = bean.lastBrewed else { return nil }
            let days = Calendar.current.dateComponents([.day], from: last, to: now).day ?? 0
            guard days >= brewAgainAfterDays else { return nil }
            return (bean, avg, days)
        }
        .sorted { ($0.1, $0.2) > ($1.1, $1.2) }
        .prefix(3)
        for (bean, avg, days) in again {
            out.append(.init(id: "again:" + beanKey(bean), symbol: "arrow.clockwise",
                             title: "Brew \(bean.displayName) again",
                             reason: "You rate it \(avg.starText) on average, and it's been \(days) days",
                             bean: bean))
        }
        return out
    }

    // MARK: What to buy next

    private static func lookFor(_ traits: [Field: Trait]) -> PalateRecommendation? {
        guard let phrase = describe(traits) else { return nil }
        let id = "look:" + Field.allCases.map { traits[$0]?.value.lowercased() ?? "" }.joined(separator: "|")
        let beans = traits.values.map(\.beans).min() ?? 0
        return .init(id: id, symbol: "bag",
                     title: "Look for \(phrase) next",
                     reason: "What your 4★+ cups have in common, across \(beans) beans")
    }

    // MARK: Brew tweaks

    static let minBrewsForTweak = 4

    /// Per method: how the user's 4★+ brews differ from the rest in temperature and ratio.
    private static func tweaks(_ rated: [Brew]) -> [PalateRecommendation] {
        let byMethod = Dictionary(grouping: rated.filter { !$0.method.trimmed.isEmpty }) { $0.method.trimmed.lowercased() }
        var out: [(PalateRecommendation, Int)] = []
        for (key, group) in byMethod where group.count >= minBrewsForTweak {
            let method = group[0].method.trimmed
            let best = group.filter { $0.stars >= 4.0 }
            let rest = group.filter { $0.stars < 4.0 }
            guard best.count >= 2, rest.count >= 2 else { continue }

            func temp(_ b: Brew) -> Double? { b.schedule.leadTemp ?? b.waterTemp }
            func avg(_ xs: [Double]) -> Double? { xs.count >= 2 ? xs.reduce(0, +) / Double(xs.count) : nil }

            var changes: [String] = [], bestParts: [String] = [], restParts: [String] = [], idParts: [String] = []
            if let bt = avg(best.compactMap(temp)), let rt = avg(rest.compactMap(temp)), abs(bt - rt) >= 1.5 {
                changes.append(bt > rt ? "hotter" : "cooler")
                bestParts.append("\(bt.rounded().clean)°C"); restParts.append("\(rt.rounded().clean)°C")
                idParts.append(bt > rt ? "hot" : "cool")
            }
            let isEspresso = MethodSuggestions.family(method) == .espresso
            if let br = avg(best.compactMap(\.ratio)), let rr = avg(rest.compactMap(\.ratio)),
               abs(br - rr) >= (isEspresso ? 0.3 : 0.8) {
                changes.append(br < rr ? "at a tighter ratio" : "at a longer ratio")
                bestParts.append(String(format: "1:%.1f", br)); restParts.append(String(format: "1:%.1f", rr))
                idParts.append(br < rr ? "tight" : "long")
            }
            guard !changes.isEmpty else { continue }
            let title = "Try your \(method) " + (changes.count == 1 ? changes[0] : changes.joined(separator: ", "))
            let reason = "Your 4★+ \(method) brews averaged \(bestParts.joined(separator: " at ")), the rest \(restParts.joined(separator: " at "))"
            out.append((.init(id: "tweak:\(key):" + idParts.joined(separator: "-"), symbol: "slider.horizontal.3",
                              title: title, reason: reason), group.count))
        }
        return out.sorted { $0.1 > $1.1 }.map(\.0)
    }

    // MARK: Aging

    /// e.g. title "Your sweet spot: 14–20 days after roasting", reason "That's when your Pour Over and
    /// AeroPress brews rate highest: 4.4★ on average, compared with 3.4★ at other times."
    private static func agingWindows(_ brews: [Brew]) -> [PalateRecommendation] {
        Freshness.Kind.allCases.compactMap { kind in
            guard let peak = Freshness.learnedPeak(kind, brews: brews) else { return nil }
            let days = "\(peak.days.lowerBound)–\(peak.days.upperBound)"
            let title = kind == .filter
                ? "Your sweet spot: \(days) days after roasting"
                : "Your \(kind.label) sweet spot: \(days) days after roasting"
            let names = peak.methods.prefix(3)
            let what = names.isEmpty ? "\(kind.label) brews"
                : (names.count == 1 ? names[names.startIndex] : names.dropLast().joined(separator: ", ") + " and " + names.last!) + " brews"
            let compare = peak.outside.map { ", compared with \($0.starText) at other times" } ?? ""
            return .init(id: "aging:\(kind.label):\(days)", symbol: "calendar", title: title,
                         reason: "That's when your \(what) rate highest: \(peak.average.starText) on average\(compare).")
        }
    }
}
