import Foundation

/// A brew packed into a link, so it can be sent to a friend with no server or account.
///
/// Link shape: `https://www.brewjournalapp.com/r#1.<base64url JSON>`.
/// Everything after `#` stays in the browser or app; it is never sent to the web server.
/// The number before the dot is the format version. A newer version than this app knows
/// shows "Update Brew Journal to open this" instead of failing.
///
/// The site's `r/index.html` page reads the same format, so keep the two in step.
struct SharedBrew: Codable, Equatable {
    static let formatVersion = 1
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

    var method: String { m ?? "" }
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

    var url: URL {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let json = (try? encoder.encode(self)) ?? Data("{}".utf8)
        return URL(string: "\(Self.webBase)#\(Self.formatVersion).\(json.base64URLEncoded)")!
    }

    /// Whether this URL is meant for the shared-brew screen at all.
    static func isBrewLink(_ url: URL) -> Bool {
        if url.scheme == appScheme { return url.host() == "r" }
        guard let host = url.host()?.lowercased(),
              host == "www.brewjournalapp.com" || host == "brewjournalapp.com" else { return false }
        let path = url.path()
        return path == "/r" || path == "/r/" || path == "/r/index.html"
    }

    static func decode(_ url: URL) -> Result<SharedBrew, LinkError> {
        guard isBrewLink(url) else { return .failure(.notABrewLink) }
        guard let fragment = url.fragment(percentEncoded: false),
              let dot = fragment.firstIndex(of: ".") else { return .failure(.unreadable) }
        guard let version = Int(fragment[..<dot]) else { return .failure(.unreadable) }
        if version > formatVersion { return .failure(.newerVersion) }
        guard let data = Data(base64URLEncoded: String(fragment[fragment.index(after: dot)...])),
              let brew = try? JSONDecoder().decode(SharedBrew.self, from: data)
        else { return .failure(.unreadable) }
        return .success(brew)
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
