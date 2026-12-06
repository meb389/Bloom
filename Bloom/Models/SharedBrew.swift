import Foundation

/// A brew or a saved recipe packed into a link, so it can be sent to a friend with no server or account.
///
/// Link shape: `https://www.brewjournalapp.com/r#2.<base64url of raw-deflated JSON array>`.
/// Recipe links use version 3 (the same array plus the recipe name), so apps from before
/// recipes existed ask to be updated rather than showing a recipe as a brew.
/// Everything after `#` stays in the browser or app; it is never sent to the web server.
/// The number before the dot is the format version. A newer version than this app knows
/// shows "Update Brew Journal to open this" instead of failing.
///
/// Links must stay short: Messages (and Apple's link detector generally) only treats up to
/// 334 characters as one link and sends the rest as plain text. See `maxLinkLength`.
///
/// The site's `r.html` page reads the same format, so keep the two in step.
struct SharedBrew: Codable, Equatable {
    /// 1 was an uncompressed JSON object (never released). 2 is the compact, compressed array.
    /// 3 is a version 2 array with the recipe name added; used only for recipes, so brew links
    /// still open in older versions of the app.
    static let formatVersion = 2
    static let recipeFormatVersion = 3
    static let webBase = "https://www.brewjournalapp.com/r"
    /// Also accepted, for testing without a deployed site: `brewjournal://r#1.…`
    static let appScheme = "brewjournal"

    struct SharedBean: Codable, Equatable {
        var n: String?    // name
        var r: String?    // roaster
        var o: String?    // origin
        var rg: String?   // region
        var pr: String?   // producer
        var va: String?   // varietal
        var p: String?    // process
        var rl: String?   // roast level
        var al: String?   // altitude
        var tn: [String]? // roaster's tasting notes
    }

    /// One stage of the pour schedule: [seconds, temp, water, pressure] plus an optional setting.
    struct SharedStep: Codable, Equatable {
        var s: Int?
        var t: Double?
        var w: Double?
        var p: Double?
        var x: String?
    }

    var b: SharedBean?
    var m: String?          // method
    var g: String?          // grinder
    var gs: String?         // grind setting
    var d: Double?          // dose, g
    var w: Double?          // water / yield, g
    var t: Double?          // lead water temp, °C
    var s: Int?             // total brew time, seconds
    var sb: SharedStep?     // first stage (bloom, pre-infusion…)
    var sp: [SharedStep]?   // following stages
    var r: Double?          // rating, 1.0–5.0
    var f: [Int]?           // flavor profile: acidity, sweetness, body, bitterness, aftertaste (0 = not set)
    var fn: [String]?       // tasting notes from the brew
    var rn: String?         // recipe name; set only when a saved recipe is shared

    var isRecipe: Bool { rn != nil }
}

// MARK: - From and to the app's models

extension SharedBrew {
    /// Private notes and photos are never included.
    init(_ brew: Brew) {
        if let bean = brew.bean {
            b = SharedBean(n: bean.name.nonEmpty, r: bean.roaster.nonEmpty, o: bean.origin.nonEmpty,
                           rg: bean.region.nonEmpty, pr: bean.producer.nonEmpty, va: bean.varietal.nonEmpty,
                           p: bean.process.nonEmpty, rl: bean.roastLevel.nonEmpty, al: bean.altitude.nonEmpty,
                           tn: bean.tastingNotes.isEmpty ? nil : bean.tastingNotes)
        }
        m = brew.method.nonEmpty
        g = brew.grinder.nonEmpty
        gs = brew.grindSetting.nonEmpty
        d = brew.dose; w = brew.water; t = brew.waterTemp; s = brew.brewSeconds
        let schedule = brew.schedule
        if !schedule.isEmpty {
            sb = schedule.bloom.isEmpty ? nil : SharedStep(schedule.bloom)
            let pulses = schedule.pulses.filter { !$0.isEmpty }
            sp = pulses.isEmpty ? nil : pulses.map(SharedStep.init)
        }
        r = brew.stars > 0 ? brew.stars : nil
        if brew.hasProfile {
            f = [brew.acidity, brew.sweetness, brew.body, brew.bitterness, brew.aftertaste]
        }
        fn = brew.flavorNotes.isEmpty ? nil : brew.flavorNotes
    }

    /// A saved recipe's settings. Its notes are never included.
    init(_ recipe: Recipe) {
        rn = recipe.displayName
        m = recipe.method.nonEmpty
        g = recipe.grinder.nonEmpty
        gs = recipe.grindSetting.nonEmpty
        d = recipe.dose; w = recipe.water; t = recipe.waterTemp; s = recipe.brewSeconds
        let schedule = recipe.schedule
        if !schedule.isEmpty {
            sb = schedule.bloom.isEmpty ? nil : SharedStep(schedule.bloom)
            let pulses = schedule.pulses.filter { !$0.isEmpty }
            sp = pulses.isEmpty ? nil : pulses.map(SharedStep.init)
        }
    }

    /// A new, not-yet-inserted recipe with the shared settings. Like a shared brew, the grind
    /// isn't copied into the settings (it won't match another grinder); it's kept in the notes.
    func makeRecipe() -> Recipe {
        let recipe = Recipe()
        recipe.name = rn ?? ""
        recipe.method = m ?? ""
        recipe.dose = d; recipe.water = w; recipe.waterTemp = t; recipe.brewSeconds = s
        recipe.schedule = schedule
        if let grindNote { recipe.notes = "Shared grind: \(grindNote)." }
        return recipe
    }

    var method: String { m ?? "" }

    /// For recipe links. The sender's recipe always has a display name, but a cut-down link may not.
    var recipeName: String {
        rn?.nonEmpty ?? method.nonEmpty.map { "\($0) recipe" } ?? "Shared recipe"
    }
    var style: BrewStyle { BrewStyle.forMethod(method) }

    var schedule: PourSchedule {
        var out = PourSchedule()
        if let sb { out.bloom = sb.step }
        out.pulses = (sp ?? []).map(\.step)
        if out.isEmpty, let t { out.bloom.temp = t }
        return out
    }

    var ratioText: String? {
        guard let d, let w, d > 0 else { return nil }
        return "1:\(String(format: "%.1f", w / d))"
    }

    var brewTimeText: String? {
        guard let s, s > 0 else { return nil }
        return style.totalEntry.display(s)
    }

    /// Grind settings don't carry between grinders, so they're shown, never copied.
    /// e.g. "24 on a Comandante C40", "24", or nil.
    var grindNote: String? {
        switch (gs?.nonEmpty, g?.nonEmpty) {
        case let (setting?, grinder?): "\(setting) on a \(grinder)"
        case let (setting?, nil): setting
        default: nil
        }
    }

    var profile: [FlavorAxis: Int] {
        guard let f, f.count == FlavorAxis.allCases.count else { return [:] }
        return Dictionary(uniqueKeysWithValues: zip(FlavorAxis.allCases, f.map { min(5, max(0, $0)) }))
    }

    var hasProfile: Bool { profile.values.contains { $0 > 0 } }

    var beanName: String {
        let name = b?.n?.nonEmpty ?? b?.o?.nonEmpty ?? b?.r.map { "\($0) beans" }
        return name ?? "Unnamed beans"
    }

    var beanSubtitle: String {
        [b?.r, b?.o, b?.p].compactMap { $0?.nonEmpty }.filter { $0 != beanName }.joined(separator: " · ")
    }

    /// A new, not-yet-inserted bean with the shared details.
    func makeBean() -> Bean {
        let bean = Bean()
        bean.name = b?.n ?? ""; bean.roaster = b?.r ?? ""; bean.origin = b?.o ?? ""
        bean.region = b?.rg ?? ""; bean.producer = b?.pr ?? ""; bean.varietal = b?.va ?? ""
        bean.process = b?.p ?? ""; bean.roastLevel = b?.rl ?? ""; bean.altitude = b?.al ?? ""
        bean.tastingNotes = b?.tn ?? []
        return bean
    }

    /// The bean in the library with the same name and roaster, if there is one.
    func matchingBean(in beans: [Bean]) -> Bean? {
        guard let b, b.n?.nonEmpty != nil || b.r?.nonEmpty != nil else { return nil }
        func same(_ x: String?, _ y: String) -> Bool {
            (x ?? "").trimmed.caseInsensitiveCompare(y.trimmed) == .orderedSame
        }
        return beans.first { same(b.n, $0.name) && same(b.r, $0.roaster) }
    }
}

extension SharedBrew.SharedStep {
    init(_ step: PourStep) {
        s = step.seconds; t = step.temp; w = step.water; p = step.pressure; x = step.setting?.nonEmpty
    }

    var step: PourStep {
        PourStep(seconds: s, temp: t, water: w, pressure: p, setting: x)
    }
}

// MARK: - Links

extension SharedBrew {
    enum LinkError: Error, Equatable {
        case notABrewLink
        case newerVersion   // made by a newer Brew Journal
        case unreadable
    }

    /// Apple's link detector keeps links up to 334 characters whole; leave some room.
    static let maxLinkLength = 320

    /// The shortest-to-fit link: drops the least important details if the full brew is too long.
    var url: URL {
        var fallback: URL?
        for candidate in trimmedForLink() {
            guard let url = Self.makeURL(candidate) else { continue }
            if url.absoluteString.count <= Self.maxLinkLength { return url }
            fallback = url
        }
        return fallback ?? URL(string: Self.webBase)!
    }

    /// Versions of this brew from full to minimal, in the order details are given up.
    func trimmedForLink() -> [SharedBrew] {
        var steps = [self]
        var b = self
        b.b?.tn = nil; steps.append(b)                                         // roaster's tasting notes
        b.b?.rg = nil; b.b?.pr = nil; b.b?.va = nil; b.b?.al = nil; steps.append(b) // extra bean details
        if let notes = b.fn, notes.count > 3 { b.fn = Array(notes.prefix(3)); steps.append(b) }
        b.fn = nil; steps.append(b)                                            // brew tasting notes
        b.f = nil; steps.append(b)                                             // flavor profile
        b.g = nil; steps.append(b)                                             // grinder name
        b.rn = b.rn.map { String($0.prefix(40)) }
        // Last resort: shorten every piece of text.
        func cut(_ t: String?) -> String? { t.map { String($0.prefix(24)) } }
        b.m = cut(b.m); b.gs = cut(b.gs)
        if var bean = b.b {
            bean.n = cut(bean.n); bean.r = cut(bean.r); bean.o = cut(bean.o); bean.p = cut(bean.p); bean.rl = cut(bean.rl)
            b.b = bean
        }
        steps.append(b)
        return steps
    }

    private static func makeURL(_ brew: SharedBrew) -> URL? {
        guard let json = try? JSONEncoder().encode(brew.wireArray),
              let packed = try? (json as NSData).compressed(using: .zlib) as Data   // raw DEFLATE
        else { return nil }
        let version = brew.isRecipe ? recipeFormatVersion : formatVersion
        return URL(string: "\(webBase)#\(version).\(packed.base64URLEncoded)")
    }

    /// Whether this URL is meant for the shared-brew screen at all.
    static func isBrewLink(_ url: URL) -> Bool {
        if url.scheme == appScheme { return url.host() == "r" }
        guard let host = url.host()?.lowercased(),
              host == "www.brewjournalapp.com" || host == "brewjournalapp.com" else { return false }
        let path = url.path()
        return path == "/r" || path == "/r/" || path == "/r.html"
    }

    static func decode(_ url: URL) -> Result<SharedBrew, LinkError> {
        guard isBrewLink(url) else { return .failure(.notABrewLink) }
        guard let fragment = url.fragment(percentEncoded: false),
              let dot = fragment.firstIndex(of: "."),
              let version = Int(fragment[..<dot]) else { return .failure(.unreadable) }
        if version > recipeFormatVersion { return .failure(.newerVersion) }
        guard version == formatVersion || version == recipeFormatVersion,
              let packed = Data(base64URLEncoded: String(fragment[fragment.index(after: dot)...])),
              let json = try? (packed as NSData).decompressed(using: .zlib) as Data,
              let wire = try? JSONDecoder().decode(WireValue.self, from: json),
              var brew = SharedBrew(wire: wire)
        else { return .failure(.unreadable) }
        // Only version 3 links are recipes; ignore a name slipped into a brew link.
        if version == formatVersion { brew.rn = nil }
        else if brew.rn == nil { brew.rn = "" }
        return .success(brew)
    }
}

// MARK: - Compact wire format (version 2)

/// A JSON value. The link stores the brew as a positional array, without key names, to keep it short:
///
///     [ bean, beanTastingNotes, method, grinder, grindSetting, dose, water, temp, seconds,
///       stages, rating, profile, tastingNotes, recipeName ]
///
/// - bean: [name, roaster, origin, region, producer, varietal, process, roast, altitude] ("" = none), or null
/// - stages: [[seconds, temp, water, pressure, setting], …], first stage first; trailing nulls dropped
/// - profile: [acidity, sweetness, body, bitterness, aftertaste], 0 = not set
/// - recipeName: version 3 (recipe) links only
/// Trailing nulls are dropped from every array.
enum WireValue: Codable, Equatable {
    case null, number(Double), string(String), array([WireValue])

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let n = try? c.decode(Double.self) { self = .number(n) }
        else if let s = try? c.decode(String.self) { self = .string(s) }
        else { self = .array(try c.decode([WireValue].self)) }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .null: try c.encodeNil()
        case .number(let n): try c.encode(n)
        case .string(let s): try c.encode(s)
        case .array(let a): try c.encode(a)
        }
    }

    static func text(_ s: String?) -> WireValue { s.map(WireValue.string) ?? .null }
    static func num(_ d: Double?) -> WireValue { d.map(WireValue.number) ?? .null }
    static func num(_ i: Int?) -> WireValue { i.map { .number(Double($0)) } ?? .null }
    static func texts(_ a: [String]?) -> WireValue { a.map { .array($0.map(WireValue.string)) } ?? .null }

    /// Drops trailing nulls (and empty strings) so short brews make short links.
    static func trimmed(_ items: [WireValue]) -> WireValue {
        var items = items
        while let last = items.last, last == .null || last == .string("") { items.removeLast() }
        return .array(items)
    }

    var string: String? { if case .string(let s) = self, !s.isEmpty { s } else { nil } }
    var double: Double? { if case .number(let n) = self, n.isFinite { n } else { nil } }
    var int: Int? { double.map { Int($0) } }
    var items: [WireValue]? { if case .array(let a) = self { a } else { nil } }
    var strings: [String]? { items.map { $0.compactMap(\.string) }.flatMap { $0.isEmpty ? nil : $0 } }
    subscript(_ i: Int) -> WireValue { guard let a = items, i < a.count else { return .null }; return a[i] }
}

extension SharedBrew {
    var wireArray: WireValue {
        let bean: WireValue = b.map { b in
            .trimmed([b.n, b.r, b.o, b.rg, b.pr, b.va, b.p, b.rl, b.al].map { .string($0 ?? "") })
        } ?? .null
        var stages: [WireValue] = []
        if sb != nil || sp != nil {
            stages = ([sb ?? SharedStep()] + (sp ?? [])).map { step in
                .trimmed([.num(step.s), .num(step.t), .num(step.w), .num(step.p), .text(step.x)])
            }
        }
        return .trimmed([
            bean, .texts(b?.tn), .text(m), .text(g), .text(gs),
            .num(d), .num(w), .num(t), .num(s),
            stages.isEmpty ? .null : .array(stages),
            .num(r), f.map { .array($0.map { .number(Double($0)) }) } ?? .null, .texts(fn),
            .text(rn),
        ])
    }

    init?(wire: WireValue) {
        guard wire.items != nil else { return nil }
        if let bean = wire[0].items {
            func at(_ i: Int) -> String? { i < bean.count ? bean[i].string : nil }
            b = SharedBean(n: at(0), r: at(1), o: at(2), rg: at(3), pr: at(4), va: at(5), p: at(6), rl: at(7), al: at(8),
                           tn: wire[1].strings)
        }
        m = wire[2].string; g = wire[3].string; gs = wire[4].string
        d = wire[5].double; w = wire[6].double; t = wire[7].double; s = wire[8].int
        if let stages = wire[9].items, !stages.isEmpty {
            let steps = stages.map { v in
                SharedStep(s: v[0].int, t: v[1].double, w: v[2].double, p: v[3].double, x: v[4].string)
            }
            let first = steps[0]
            sb = (first.s, first.t, first.w, first.p, first.x) == (nil, nil, nil, nil, nil) ? nil : first
            sp = steps.count > 1 ? Array(steps.dropFirst()) : nil
        }
        r = wire[10].double
        f = wire[11].items?.compactMap(\.int)
        fn = wire[12].strings
        rn = wire[13].string
    }
}

extension Data {
    var base64URLEncoded: String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    init?(base64URLEncoded text: String) {
        var s = text.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        s += String(repeating: "=", count: (4 - s.count % 4) % 4)
        self.init(base64Encoded: s)
    }
}

extension String {
    var nonEmpty: String? {
        let t = trimmed
        return t.isEmpty ? nil : t
    }
}
