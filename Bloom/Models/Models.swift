import Foundation
import SwiftData

// Every field is optional so a bean or brew can be saved with as little
// (or as much) detail as the user wants. All data lives on-device in SwiftData.

@Model
final class Bean {
    var name: String = ""
    var roaster: String = ""
    var origin: String = ""
    var region: String = ""
    var producer: String = ""
    var varietal: String = ""
    var process: String = ""          // Washed, Natural, Honey…
    var roastLevel: String = ""       // Light, Medium…
    var roastDate: Date?
    var altitude: String = ""
    var tastingNotes: [String] = []   // roaster's notes on the bag
    var notes: String = ""
    var isFavorite: Bool = false
    var isFinished: Bool = false
    var createdAt: Date = Date()

    @Attribute(.externalStorage) var photoData: Data?

    @Relationship(deleteRule: .cascade, inverse: \Brew.bean)
    var brews: [Brew] = []

    init() {}

    var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty { return trimmed }
        if !origin.isEmpty { return origin }
        if !roaster.isEmpty { return "\(roaster) beans" }
        return "Untitled beans"
    }

    var subtitle: String {
        [roaster, origin, process]
            .filter { !$0.isEmpty && $0 != displayName }
            .joined(separator: " · ")
    }

    var ratedBrews: [Brew] { brews.filter { $0.stars > 0 } }

    var averageRating: Double? {
        let rated = ratedBrews
        guard !rated.isEmpty else { return nil }
        return rated.map(\.stars).reduce(0, +) / Double(rated.count)
    }

    var bestBrew: Brew? {
        ratedBrews.max { ($0.stars, $0.date) < ($1.stars, $1.date) }
    }

    var lastBrewed: Date? { brews.map(\.date).max() }

    // MARK: Bag tracking

    /// Grams in the bag. nil = not tracked.
    var bagSize: Double?
    /// When the current bag was opened. Brews before this belong to an earlier bag. nil = count every brew.
    var bagStartedAt: Date?
    /// Grams left as the user last corrected it by hand (after weighing, spilling or sharing). nil = estimate from brews.
    var bagGramsCorrected: Double?
    /// When that correction was made. Brews from then on are taken off the corrected amount.
    var bagCorrectedAt: Date?

    /// A bag with this many brews left or fewer shows as running low.
    static let lowBrewsLeft = 5
    /// A bag with this many brews left or fewer offers "Mark bag finished".
    static let nearlyEmptyBrewsLeft = 2

    /// Brews made from the current bag.
    var brewsFromBag: [Brew] {
        guard let start = bagStartedAt else { return brews }
        return brews.filter { $0.date >= start }
    }

    /// The dose used for estimates: the average of the last few brews that recorded one.
    var typicalDose: Double? {
        let doses = brews.sorted { $0.date > $1.date }.compactMap(\.dose).filter { $0 > 0 }.prefix(5)
        guard !doses.isEmpty else { return nil }
        return doses.reduce(0, +) / Double(doses.count)
    }

    /// Grams left in the bag. Brews logged without a dose count as the typical dose.
    /// After a correction by hand, counts down from that amount instead of the bag size.
    var gramsLeft: Double? {
        guard let bagSize, bagSize > 0 else { return nil }
        let fallback = typicalDose ?? 0
        if let corrected = bagGramsCorrected, let at = bagCorrectedAt {
            let used = brewsFromBag.filter { $0.date >= at }.reduce(0) { $0 + ($1.dose ?? fallback) }
            return max(0, corrected - used)
        }
        let used = brewsFromBag.reduce(0) { $0 + ($1.dose ?? fallback) }
        return max(0, bagSize - used)
    }

    /// Set what's left in the bag by hand. Clamped to the bag size.
    func correctGramsLeft(_ grams: Double) {
        guard let bagSize, bagSize > 0 else { return }
        bagGramsCorrected = min(max(0, grams), bagSize)
        bagCorrectedAt = Date()
    }

    /// Go back to estimating from brews alone.
    func clearGramsCorrection() {
        bagGramsCorrected = nil
        bagCorrectedAt = nil
    }

    /// Whole brews left at the typical dose. nil until there's a bag size and at least one dose.
    var brewsLeft: Int? {
        guard let left = gramsLeft, let dose = typicalDose, dose > 0 else { return nil }
        return Int((left / dose).rounded(.down))
    }

    var isRunningLow: Bool {
        guard !isFinished, let left = brewsLeft else { return false }
        return left <= Self.lowBrewsLeft
    }

    var isNearlyEmpty: Bool {
        guard !isFinished, let left = brewsLeft else { return false }
        return left <= Self.nearlyEmptyBrewsLeft
    }

    /// e.g. "About 4 brews left", "About 1 brew left", "Bag about empty".
    var brewsLeftText: String? {
        guard let left = brewsLeft else { return nil }
        if left == 0 { return "Bag about empty" }
        return "About \(left) brew\(left == 1 ? "" : "s") left"
    }

    /// Start counting a fresh bag of the same coffee.
    func startNewBag() {
        bagStartedAt = Date()
        isFinished = false
        clearGramsCorrection()
    }
}

@Model
final class Brew {
    var date: Date = Date()
    var method: String = ""
    var grinder: String = ""
    var grindSetting: String = ""
    var dose: Double?            // grams of coffee
    var water: Double?           // grams of water / yield
    var waterTemp: Double?       // °C
    var brewSeconds: Int?

    var rating: Int = 0          // Whole stars. Kept in sync with `preciseRating` so older data still reads correctly.
    var preciseRating: Double = 0   // 0 = not rated, otherwise 1.0–5.0 in 0.1 steps
    // Flavor profile, 0 = not set, 1–5
    var acidity: Int = 0
    var sweetness: Int = 0
    var body: Int = 0
    var bitterness: Int = 0
    var aftertaste: Int = 0

    /// The rating to use everywhere: 0 = not rated, otherwise 1.0–5.0. Brews saved before decimal
    /// ratings only have whole stars in `rating`, so fall back to that.
    var stars: Double {
        get { preciseRating > 0 ? preciseRating : Double(rating) }
        set {
            let v = newValue <= 0 ? 0 : min(5, max(1, (newValue * 10).rounded() / 10))
            preciseRating = v
            rating = Int(v.rounded())
        }
    }

    var flavorNotes: [String] = []
    var notes: String = ""

    var bean: Bean?
    /// The saved recipe this brew started from, if any. Settings may have been changed after picking it.
    var recipe: Recipe?

    /// Dial-in helper: the change suggested for the next brew after this one (`DialInChange.raw`), "" = none.
    var dialInTip: String = ""
    /// The dial-in change this brew was made with, and the rating of the brew it set out to improve.
    var dialInApplied: String = ""
    var dialInFromRating: Double = 0

    /// JSON-encoded `PourSchedule` (bloom + pulses).
    var pourScheduleData: Data?

    init(bean: Bean? = nil) {
        self.bean = bean
    }

    var ratio: Double? {
        guard let dose, let water, dose > 0 else { return nil }
        return water / dose
    }

    var ratioText: String? {
        ratio.map { "1:\(String(format: "%.1f", $0))" }
    }

    var style: BrewStyle { BrewStyle.forMethod(method) }

    var brewTimeText: String? {
        guard let s = brewSeconds, s > 0 else { return nil }
        return style.totalEntry.display(s)
    }

    var schedule: PourSchedule {
        get { pourScheduleData.flatMap { try? JSONDecoder().decode(PourSchedule.self, from: $0) } ?? PourSchedule() }
        set { pourScheduleData = newValue.isEmpty ? nil : try? JSONEncoder().encode(newValue) }
    }

    var hasProfile: Bool {
        [acidity, sweetness, body, bitterness, aftertaste].contains { $0 > 0 }
    }

    var profile: [FlavorAxis: Int] {
        [.acidity: acidity, .sweetness: sweetness, .body: body,
         .bitterness: bitterness, .aftertaste: aftertaste]
    }

    func set(_ axis: FlavorAxis, _ value: Int) {
        switch axis {
        case .acidity: acidity = value
        case .sweetness: sweetness = value
        case .body: body = value
        case .bitterness: bitterness = value
        case .aftertaste: aftertaste = value
        }
    }

    /// Copies the dial-in settings (not the tasting results) to a new brew.
    func duplicateSettings() -> Brew {
        let b = Brew(bean: bean)
        b.method = method
        b.grinder = grinder
        b.grindSetting = grindSetting
        b.dose = dose
        b.water = water
        b.waterTemp = waterTemp
        b.brewSeconds = brewSeconds
        b.pourScheduleData = pourScheduleData
        return b
    }
}

// MARK: - Saved recipe

/// A named set of brew settings, reusable with any beans (e.g. "My 1:2 espresso", "4:6 method").
@Model
final class Recipe {
    var name: String = ""
    var method: String = ""
    var grinder: String = ""
    var grindSetting: String = ""
    var dose: Double?
    var water: Double?
    var waterTemp: Double?
    var brewSeconds: Int?
    /// JSON-encoded `PourSchedule`, same as `Brew`.
    var pourScheduleData: Data?
    var notes: String = ""
    var createdAt: Date = Date()

    /// Brews that started from this recipe. Deleting the recipe keeps the brews.
    @Relationship(deleteRule: .nullify, inverse: \Brew.recipe)
    var brews: [Brew] = []

    init() {}

    var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty { return trimmed }
        return method.isEmpty ? "Untitled recipe" : "\(method) recipe"
    }

    var ratio: Double? {
        guard let dose, let water, dose > 0 else { return nil }
        return water / dose
    }

    var ratioText: String? { ratio.map { "1:\(String(format: "%.1f", $0))" } }

    var style: BrewStyle { BrewStyle.forMethod(method) }

    var brewTimeText: String? {
        guard let s = brewSeconds, s > 0 else { return nil }
        return style.totalEntry.display(s)
    }

    var schedule: PourSchedule {
        get { pourScheduleData.flatMap { try? JSONDecoder().decode(PourSchedule.self, from: $0) } ?? PourSchedule() }
        set { pourScheduleData = newValue.isEmpty ? nil : try? JSONEncoder().encode(newValue) }
    }

    /// e.g. "Pour Over · 15 g · 1:16.7 · 3:15"
    var summary: String {
        var parts: [String] = []
        if !method.isEmpty { parts.append(method) }
        if let dose { parts.append("\(dose.clean) g") }
        if let r = ratioText { parts.append(r) }
        if let t = brewTimeText { parts.append(t) }
        else if let sched = style.summary(schedule) { parts.append(sched) }
        return parts.isEmpty ? "No settings yet" : parts.joined(separator: " · ")
    }

    var ratedBrews: [Brew] { brews.filter { $0.stars > 0 } }

    var averageRating: Double? {
        let rated = ratedBrews
        guard !rated.isEmpty else { return nil }
        return rated.map(\.stars).reduce(0, +) / Double(rated.count)
    }

    var lastUsed: Date? { brews.map(\.date).max() }
}

// MARK: - Pour schedule

/// One stage of a brew: the bloom / pre-infusion / heat-up / steep, or a following pulse / extraction / flow.
/// What each field means depends on the method; see `BrewStyle`.
struct PourStep: Codable, Hashable, Identifiable {
    var id = UUID()
    var seconds: Int?
    var temp: Double?      // °C
    var water: Double?     // grams
    var pressure: Double?  // bar (espresso)
    var setting: String?   // free text, e.g. moka heat level, cold brew "Fridge", siphon stirs

    var isEmpty: Bool {
        seconds == nil && temp == nil && water == nil && pressure == nil && (setting ?? "").isEmpty
    }
}

struct PourSchedule: Codable, Hashable {
    var bloom = PourStep()
    var pulses: [PourStep] = []

    var isEmpty: Bool { bloom.isEmpty && pulses.allSatisfy(\.isEmpty) }

    /// The first temperature recorded, used as the brew's headline water temp.
    var leadTemp: Double? { bloom.temp ?? pulses.lazy.compactMap(\.temp).first }

}

func formatDuration(_ s: Int) -> String { String(format: "%d:%02d", s / 60, s % 60) }

/// Accepts "3:30", "3m30", "210" (seconds) or "3.5" (minutes).
func parseDuration(_ text: String) -> Int? {
    let t = text.trimmingCharacters(in: .whitespaces)
    guard !t.isEmpty else { return nil }
    let parts = t.split(whereSeparator: { ":m ".contains($0) }).map(String.init)
    if parts.count == 2, let m = Int(parts[0]), let s = Int(parts[1].trimmingCharacters(in: .letters)) {
        return m * 60 + s
    }
    if let n = Double(t.replacingOccurrences(of: "s", with: "")) {
        return n < 15 ? Int(n * 60) : Int(n)
    }
    return nil
}

enum FlavorAxis: String, CaseIterable, Identifiable {
    case acidity, sweetness, body, bitterness, aftertaste
    var id: String { rawValue }
    var label: String { rawValue.capitalized }
    var lowLabel: String {
        switch self {
        case .acidity: "Flat"
        case .sweetness: "Dry"
        case .body: "Light"
        case .bitterness: "Mild"
        case .aftertaste: "Short"
        }
    }
    var highLabel: String {
        switch self {
        case .acidity: "Bright"
        case .sweetness: "Syrupy"
        case .body: "Heavy"
        case .bitterness: "Sharp"
        case .aftertaste: "Lingering"
        }
    }
}

// MARK: - Suggested values (users can always type their own)

enum Suggestions {
    static let methods = ["Pour Over", "Espresso", "AeroPress", "French Press",
                          "Chemex", "Moka Pot", "Cold Brew", "Drip", "Siphon"]
    static let processes = ["Washed", "Natural", "Honey", "Anaerobic", "Wet-hulled", "Experimental"]
    static let roastLevels = ["Light", "Medium-Light", "Medium", "Medium-Dark", "Dark"]
    static let flavorNotes = [
        "Chocolate", "Caramel", "Nutty", "Brown Sugar", "Honey", "Vanilla",
        "Citrus", "Berry", "Stone Fruit", "Tropical", "Apple", "Grape",
        "Floral", "Jasmine", "Tea-like", "Spice", "Earthy", "Smoky",
        "Winey", "Toffee", "Cherry", "Lemon", "Molasses", "Herbal"
    ]

    static func methodSymbol(_ method: String) -> String {
        switch method {
        case "Espresso": "cup.and.saucer.fill"
        case "Cold Brew": "snowflake"
        case "French Press", "Moka Pot", "Siphon": "flask.fill"
        default: "drop.fill"
        }
    }
}
