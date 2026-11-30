import Foundation

/// Pure rules behind the "Your ideal cup" section. No SwiftData here, so it's easy to reason about and test.
enum PalateInsights {
    /// The section unlocks once there are at least this many rated brews, from at least this many different beans.
    static let minRatedBrews = 4
    static let minDistinctBeans = 4

    /// Brews rated 4.5 or higher count double toward your ideal cup; 4.0–4.4 count once; everything else is ignored.
    static func lovedWeight(rating: Double) -> Double {
        if rating >= 4.5 { return 2 }
        if rating >= 4.0 { return 1 }
        return 0
    }

    /// Brews rated under 2 (the old 1★) feed the "avoid" side. 0 means not rated.
    static func isDisliked(rating: Double) -> Bool { rating > 0 && rating < 2 }

    struct Sample {
        var weight: Double
        var profile: [FlavorAxis: Int]   // 0 = not set
    }

    /// Weighted average per axis. Unset sliders (0) are skipped; an axis with no data is left out.
    static func weightedProfile(_ samples: [Sample]) -> [FlavorAxis: Double] {
        var out: [FlavorAxis: Double] = [:]
        for axis in FlavorAxis.allCases {
            var total = 0.0, weights = 0.0
            for s in samples where s.weight > 0 {
                let v = s.profile[axis] ?? 0
                guard v > 0 else { continue }
                total += Double(v) * s.weight
                weights += s.weight
            }
            if weights > 0 { out[axis] = total / weights }
        }
        return out
    }

    enum Level { case low, medium, high }

    /// Splits the 1–5 scale into thirds: below 2.5 is low, above 3.5 is high, the rest is medium.
    static func level(_ value: Double) -> Level {
        if value < 2.5 { return .low }
        if value > 3.5 { return .high }
        return .medium
    }

    static func phrase(_ axis: FlavorAxis, _ level: Level) -> String {
        switch (axis, level) {
        case (.acidity, .low): "low acidity"
        case (.acidity, .medium): "balanced acidity"
        case (.acidity, .high): "bright acidity"
        case (.sweetness, .low): "little sweetness"
        case (.sweetness, .medium): "moderate sweetness"
        case (.sweetness, .high): "plenty of sweetness"
        case (.body, .low): "light body"
        case (.body, .medium): "medium body"
        case (.body, .high): "heavy body"
        case (.bitterness, .low): "little bitterness"
        case (.bitterness, .medium): "gentle bitterness"
        case (.bitterness, .high): "sharp bitterness"
        case (.aftertaste, .low): "a short finish"
        case (.aftertaste, .medium): "a medium finish"
        case (.aftertaste, .high): "a lingering finish"
        }
    }

    static func ideal(_ loved: [FlavorAxis: Double]) -> String {
        let parts = FlavorAxis.allCases.compactMap { axis in loved[axis].map { phrase(axis, level($0)) } }
        guard !parts.isEmpty else { return "You enjoy a balanced cup." }
        return "You tend to love cups with \(list(parts))."
    }

    /// Mentions only the low/high traits of 1★ brews that differ from what you love,
    /// so it never tells you to avoid something your favourite cups also have.
    static func avoid(disliked: [FlavorAxis: Double], loved: [FlavorAxis: Double]) -> String? {
        let parts = FlavorAxis.allCases.compactMap { axis -> String? in
            guard let d = disliked[axis] else { return nil }
            let dl = level(d)
            guard dl != .medium else { return nil }
            if let l = loved[axis], level(l) == dl { return nil }
            return phrase(axis, dl)
        }
        guard !parts.isEmpty else { return nil }
        return "Avoid cups with \(list(parts))."
    }

    private static func list(_ parts: [String]) -> String {
        parts.count == 1 ? parts[0] : parts.dropLast().joined(separator: ", ") + " and " + parts.last!
    }
}
