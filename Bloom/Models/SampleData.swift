#if DEBUG
import SwiftUI
import SwiftData

/// Debug-only: launch with `-seedSampleData` to fill an empty store with examples.
struct SampleDataSeeder: ViewModifier {
    @Environment(\.modelContext) private var context

    func body(content: Content) -> some View {
        content.task {
            guard ProcessInfo.processInfo.arguments.contains("-seedSampleData") else { return }
            let count = (try? context.fetchCount(FetchDescriptor<Bean>())) ?? 0
            guard count == 0 else { return }
            SampleData.insert(into: context)
        }
    }
}

enum SampleData {
    static func insert(into context: ModelContext) {
        func bean(_ name: String, _ roaster: String, _ origin: String, _ process: String,
                  _ roast: String, _ notes: [String], fav: Bool = false) -> Bean {
            let b = Bean()
            b.name = name; b.roaster = roaster; b.origin = origin; b.process = process
            b.roastLevel = roast; b.tastingNotes = notes; b.isFavorite = fav
            b.roastDate = Calendar.current.date(byAdding: .day, value: -12, to: .now)
            context.insert(b)
            return b
        }
        let guji = bean("Guji Hambela", "Forest Roasters", "Ethiopia", "Washed", "Light",
                        ["Jasmine", "Lemon", "Stone Fruit"], fav: true)
        guji.region = "Oromia"; guji.varietal = "Heirloom"; guji.altitude = "2,100 m"
        let huila = bean("Huila Pink Bourbon", "Moss & Co", "Colombia", "Natural", "Medium-Light",
                         ["Berry", "Caramel", "Winey"])
        let santos = bean("", "Corner Café", "Brazil", "Natural", "Dark", ["Chocolate", "Nutty"])
        let kenya = bean("Kirinyaga AA", "", "Kenya", "Washed", "Light", [])
        guji.bagSize = 100    // 2 × 15 g brewed → about 4 brews left (running low)
        huila.bagSize = 70    // 17 g + 18 g brewed → about 2 brews left (offers "Mark bag finished")
        santos.bagSize = 1000

        func brew(_ bean: Bean, daysAgo: Int, method: String, dose: Double, water: Double, grind: String,
                  rating: Double, profile: [Int], notes: [String]) {
            let b = Brew(bean: bean)
            b.date = Calendar.current.date(byAdding: .hour, value: -daysAgo * 24 - 2, to: .now)!
            b.method = method; b.dose = dose; b.water = water; b.grindSetting = grind
            b.grinder = "Comandante C40"; b.waterTemp = method == "Espresso" ? 93 : 96
            b.brewSeconds = method == "Espresso" ? 28 : 195
            b.stars = rating
            for (axis, v) in zip(FlavorAxis.allCases, profile) { b.set(axis, v) }
            b.flavorNotes = notes
            if method == "Pour Over" {
                var sched = PourSchedule()
                sched.bloom = PourStep(seconds: 45, temp: 96, water: 45)
                sched.pulses = [PourStep(seconds: 60, temp: 96, water: 150),
                                PourStep(seconds: 90, temp: 94, water: water)]
                b.schedule = sched
            }
            context.insert(b)
        }
        brew(guji, daysAgo: 0, method: "Pour Over", dose: 15, water: 250, grind: "24 clicks", rating: 4.7,
             profile: [5, 4, 2, 1, 4], notes: ["Jasmine", "Lemon", "Tea-like"])
        brew(guji, daysAgo: 2, method: "Pour Over", dose: 15, water: 240, grind: "22 clicks", rating: 4.2,
             profile: [4, 4, 3, 2, 3], notes: ["Stone Fruit", "Honey"])
        brew(huila, daysAgo: 1, method: "AeroPress", dose: 17, water: 230, grind: "18 clicks", rating: 4.0,
             profile: [3, 5, 3, 1, 4], notes: ["Berry", "Caramel"])
        brew(huila, daysAgo: 4, method: "Espresso", dose: 18, water: 38, grind: "9 clicks", rating: 3.1,
             profile: [4, 3, 4, 3, 3], notes: ["Winey", "Berry"])
        brew(santos, daysAgo: 3, method: "French Press", dose: 30, water: 500, grind: "32 clicks", rating: 2.4,
             profile: [1, 2, 5, 4, 2], notes: ["Chocolate", "Smoky"])
        brew(kenya, daysAgo: 5, method: "Espresso", dose: 18, water: 30, grind: "6 clicks", rating: 1.3,
             profile: [5, 1, 2, 5, 1], notes: ["Lemon", "Herbal"])
        brew(santos, daysAgo: 6, method: "Espresso", dose: 18, water: 36, grind: "8 clicks", rating: 2.9,
             profile: [2, 3, 5, 3, 3], notes: ["Chocolate", "Nutty"])
    }
}
#endif
