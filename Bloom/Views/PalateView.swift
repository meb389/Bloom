import SwiftUI
import SwiftData
import Charts

/// Insights into what the user enjoys, derived from their rated brews.
struct PalateView: View {
    @Query(sort: \Brew.date) private var brews: [Brew]
    @Query private var beans: [Bean]
    @Query private var recipes: [Recipe]
    /// Recommendations hidden with "Not for me", one id per line. Stays on this device.
    @AppStorage("palate.hiddenRecommendations") private var hiddenRaw = ""
    /// Counts visits to Palate, so each one shows the next few recommendations.
    @AppStorage("palate.recommendationVisits") private var visits = 0

    private var rated: [Brew] { brews.filter { $0.stars > 0 } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if rated.count < 1 {
                        EmptyStateView(symbol: "chart.bar.xaxis",
                                       title: "Your palate",
                                       message: "Rate a few brews and Brew Journal will show the flavors, origins and recipes you enjoy most.")
                    } else {
                        overview
                        idealCup
                        recommendations
                        favoriteNotes
                        topBeans
                        topRecipes
                        breakdown(title: "Methods", key: \.method)
                        breakdown(title: "Origins", key: { $0.bean?.origin ?? "" })
                        breakdown(title: "Processes", key: { $0.bean?.process ?? "" })
                        breakdown(title: "Roast levels", key: { $0.bean?.roastLevel ?? "" })
                        if rated.count >= 3 { ratingTrend }
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .bloomScreen()
            .navigationTitle("Palate")
            .onAppear { visits += 1 }
            .supportButton()
            .navigationDestination(for: Bean.self) { BeanDetailView(bean: $0) }
            .navigationDestination(for: Brew.self) { BrewDetailView(brew: $0) }
            .navigationDestination(for: Recipe.self) { RecipeDetailView(recipe: $0) }
        }
    }

    // MARK: Sections

    private var overview: some View {
        HStack(spacing: 0) {
            stat("\(brews.count)", "Brews")
            Divider().frame(height: 32)
            stat("\(beans.count)", "Beans")
            Divider().frame(height: 32)
            stat(String(format: "%.1f", average(rated.map(\.stars)) ?? 0), "Avg rating")
        }
        .card()
    }

    private var distinctRatedBeans: Int { Set(rated.compactMap { $0.bean?.persistentModelID }).count }

    /// Same gate as "Your ideal cup", so early suggestions aren't based on one or two cups.
    private var insightsUnlocked: Bool { PalateRecommendations.isUnlocked(brews) }

    private var hidden: Set<String> { Set(hiddenRaw.split(separator: "\n").map(String.init)) }

    private func hide(_ id: String) {
        withAnimation { hiddenRaw = (hidden.union([id])).sorted().joined(separator: "\n") }
    }

    @ViewBuilder
    private var recommendations: some View {
        let all = insightsUnlocked ? PalateRecommendations.make(brews: brews, beans: beans, hidden: hidden) : []
        let recs = PalateRecommendations.rotated(all, visit: visits)
        if !recs.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                SectionHeader(title: "Recommended for you")
                ForEach(Array(recs.enumerated()), id: \.element.id) { i, rec in
                    if i > 0 { Divider().overlay(Theme.creamDeep) }
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: rec.symbol)
                            .foregroundStyle(Theme.moss)
                            .frame(width: 22)
                            .padding(.top, 2)
                        if let bean = rec.bean {
                            NavigationLink(value: bean) { recommendationText(rec, chevron: true) }
                                .buttonStyle(.plain)
                        } else {
                            recommendationText(rec, chevron: false)
                        }
                        Menu {
                            Button { hide(rec.id) } label: { Label("Not for me", systemImage: "hand.thumbsdown") }
                        } label: {
                            Image(systemName: "ellipsis")
                                .font(.footnote)
                                .foregroundStyle(Theme.bark.opacity(0.6))
                                .frame(width: 28, height: 28)
                                .contentShape(Rectangle())
                        }
                        .accessibilityLabel("More options for \(rec.title)")
                    }
                    .padding(.vertical, 8)
                }
                if !hidden.isEmpty {
                    Button("Show hidden suggestions") { withAnimation { hiddenRaw = "" } }
                        .font(.caption)
                        .foregroundStyle(Theme.moss)
                        .padding(.top, 4)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
        }
    }

    private func recommendationText(_ rec: PalateRecommendation, chevron: Bool) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Text(rec.title).font(.headline).foregroundStyle(Theme.forestDark)
                    .fixedSize(horizontal: false, vertical: true)
                Text(rec.reason).font(.subheadline).foregroundStyle(Theme.bark)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            if chevron {
                Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Theme.bark.opacity(0.5))
                    .padding(.top, 4)
            }
        }
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var idealCup: some View {
        let distinctBeans = distinctRatedBeans
        let unlocked = insightsUnlocked

        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Your ideal cup")
            if !unlocked {
                idealCupProgress(beans: distinctBeans, brews: rated.count)
            } else {
                let loved = PalateInsights.weightedProfile(rated.map {
                    .init(weight: PalateInsights.lovedWeight(rating: $0.stars), profile: $0.profile)
                })
                let disliked = PalateInsights.weightedProfile(rated.filter { PalateInsights.isDisliked(rating: $0.stars) }
                    .map { .init(weight: 1, profile: $0.profile) })
                let everything = PalateInsights.weightedProfile(rated.map { .init(weight: 1, profile: $0.profile) })

                if loved.isEmpty {
                    Text("Rate a brew 4.0 or higher and fill in its flavor profile to see what you love.")
                        .font(.subheadline).foregroundStyle(Theme.bark)
                } else {
                    Text(PalateInsights.ideal(loved))
                        .font(Theme.title(17))
                        .foregroundStyle(Theme.forestDark)
                    if let avoid = PalateInsights.avoid(disliked: disliked, loved: loved) {
                        Label(avoid, systemImage: "hand.raised")
                            .font(.subheadline)
                            .foregroundStyle(Theme.bark)
                    }
                    FlavorRadar(series: disliked.isEmpty
                        ? [.init(values: everything, color: Theme.sage),
                           .init(values: loved, color: Theme.forest)]
                        : [.init(values: disliked, color: Theme.bark, dashed: true),
                           .init(values: loved, color: Theme.forest)])
                    .frame(height: 240)
                    HStack(spacing: 16) {
                        legend(Theme.forest, "Loved (4.5+ counts double)")
                        if disliked.isEmpty {
                            legend(Theme.sage, "All rated brews")
                        } else {
                            legend(Theme.bark, "Rated under 2")
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(Theme.bark)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func idealCupProgress(beans: Int, brews: Int) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Rate brews from \(PalateInsights.minDistinctBeans) different beans to discover your ideal cup.")
                .font(.subheadline)
                .foregroundStyle(Theme.forestDark)
            progressRow("Beans", have: beans, need: PalateInsights.minDistinctBeans)
            progressRow("Rated brews", have: brews, need: PalateInsights.minRatedBrews)
        }
    }

    private func progressRow(_ label: String, have: Int, need: Int) -> some View {
        HStack(spacing: 10) {
            Text(label).font(.caption).foregroundStyle(Theme.bark).frame(width: 80, alignment: .leading)
            HStack(spacing: 5) {
                ForEach(0..<need, id: \.self) { i in
                    Capsule().fill(i < have ? Theme.forest : Theme.creamDeep).frame(height: 8)
                }
            }
            Text("\(min(have, need))/\(need)").font(.caption.monospacedDigit()).foregroundStyle(Theme.bark)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(min(have, need)) of \(need)")
    }

    @ViewBuilder
    private var favoriteNotes: some View {
        // Score each note by how much higher than average its brews rate. Notes on at least two brews
        // come first, so one cup can't decide a note on its own; single-brew notes only fill the chart
        // while there are fewer than three of those.
        let overall = average(rated.map(\.stars)) ?? 0
        let all: [(note: String, avg: Double, count: Int)] = Dictionary(
            grouping: rated.flatMap { b in b.flavorNotes.map { ($0, b.stars) } }, by: \.0
        )
        .map { (note: $0.key, avg: average($0.value.map(\.1)) ?? 0, count: $0.value.count) }
        .sorted { ($0.avg, $0.count) > ($1.avg, $1.count) }
        let backed = all.filter { $0.count >= PalateRecommendations.minTraitBrews }
        let scored = backed.count >= 3 ? backed : backed + all.filter { $0.count < PalateRecommendations.minTraitBrews }

        if !scored.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "Flavors you love")
                Chart(scored.prefix(6), id: \.note) { item in
                    BarMark(x: .value("Avg rating", item.avg), y: .value("Note", item.note))
                        .foregroundStyle(item.avg >= overall ? Theme.forest : Theme.sage)
                        .cornerRadius(6)
                        .annotation(position: .trailing) {
                            Text(String(format: "%.1f", item.avg)).font(.caption2).foregroundStyle(Theme.bark)
                        }
                }
                .chartXScale(domain: 0...5.5)
                .chartXAxis(.hidden)
                .chartYAxis { AxisMarks { AxisValueLabel().foregroundStyle(Theme.forestDark) } }
                .frame(height: CGFloat(min(scored.count, 6)) * 34 + 10)

                let avoid = backed.filter { $0.avg < overall - 0.5 }.suffix(3)
                if !avoid.isEmpty {
                    Text("Less your thing: " + avoid.map(\.note).joined(separator: ", "))
                        .font(.caption)
                        .foregroundStyle(Theme.bark)
                }
            }
            .card()
        }
    }

    @ViewBuilder
    private var topBeans: some View {
        let ranked = beans.compactMap { b in b.averageRating.map { (bean: b, avg: $0) } }
            .sorted { ($0.avg, $0.bean.ratedBrews.count) > ($1.avg, $1.bean.ratedBrews.count) }
            .prefix(3)
        if !ranked.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "Top beans")
                ForEach(Array(ranked.enumerated()), id: \.element.bean.id) { index, item in
                    NavigationLink(value: item.bean) {
                        HStack(spacing: 12) {
                            Text("\(index + 1)").font(Theme.title(20)).foregroundStyle(Theme.moss).frame(width: 20)
                            BeanThumbnail(data: item.bean.photoData, size: 44, corner: 10)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.bean.displayName).font(.headline).foregroundStyle(Theme.forestDark)
                                if !item.bean.subtitle.isEmpty {
                                    Text(item.bean.subtitle).font(.caption).foregroundStyle(Theme.bark).lineLimit(1)
                                }
                            }
                            Spacer()
                            StarsDisplay(rating: item.avg)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .card()
        }
    }

    /// Recipes ranked by the average rating of the brews made with them.
    @ViewBuilder
    private var topRecipes: some View {
        let ranked = recipes.compactMap { r in r.averageRating.map { (recipe: r, avg: $0) } }
            .sorted { ($0.avg, $0.recipe.ratedBrews.count) > ($1.avg, $1.recipe.ratedBrews.count) }
            .prefix(3)
        if !ranked.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "Top recipes")
                ForEach(Array(ranked.enumerated()), id: \.element.recipe.id) { index, item in
                    NavigationLink(value: item.recipe) {
                        HStack(spacing: 12) {
                            Text("\(index + 1)").font(Theme.title(20)).foregroundStyle(Theme.moss).frame(width: 20)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.recipe.displayName).font(.headline).foregroundStyle(Theme.forestDark)
                                Text([item.recipe.method.nonEmpty, "\(item.recipe.ratedBrews.count) rated brew\(item.recipe.ratedBrews.count == 1 ? "" : "s")"].compactMap { $0 }.joined(separator: " · "))
                                    .font(.caption).foregroundStyle(Theme.bark).lineLimit(1)
                            }
                            Spacer()
                            StarsDisplay(rating: item.avg)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .card()
        }
    }

    @ViewBuilder
    private func breakdown(title: String, key: @escaping (Brew) -> String) -> some View {
        let groups = Dictionary(grouping: rated.filter { !key($0).isEmpty }, by: key)
            .map { (name: $0.key, avg: average($0.value.map(\.stars)) ?? 0, count: $0.value.count) }
            .sorted { ($0.avg, $0.count) > ($1.avg, $1.count) }
        // Only worth showing once there's something to compare.
        if groups.count >= 2 {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(title: title)
                ForEach(groups.prefix(4), id: \.name) { g in
                    HStack {
                        Text(g.name).foregroundStyle(Theme.forestDark)
                        Text("\(g.count)×").font(.caption).foregroundStyle(Theme.bark)
                        Spacer()
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Theme.creamDeep)
                                Capsule().fill(Theme.forest).frame(width: geo.size.width * g.avg / 5)
                            }
                        }
                        .frame(width: 90, height: 8)
                        Text(String(format: "%.1f", g.avg))
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(Theme.forest)
                            .frame(width: 30, alignment: .trailing)
                    }
                }
            }
            .card()
        }
    }

    private var ratingTrend: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Ratings over time")
            Chart(rated) { b in
                LineMark(x: .value("Date", b.date), y: .value("Rating", b.stars))
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(Theme.sage)
                PointMark(x: .value("Date", b.date), y: .value("Rating", b.stars))
                    .foregroundStyle(Theme.forest)
            }
            .chartYScale(domain: 0...5)
            .chartYAxis { AxisMarks(values: [1, 3, 5]) { AxisGridLine().foregroundStyle(Theme.creamDeep); AxisValueLabel() } }
            .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { AxisValueLabel(format: .dateTime.month().day()) } }
            .frame(height: 160)
        }
        .card()
    }

    // MARK: Helpers

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(Theme.title(22)).foregroundStyle(Theme.forest)
            Text(label).font(.caption).foregroundStyle(Theme.bark)
        }
        .frame(maxWidth: .infinity)
    }

    private func legend(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 6) { Circle().fill(color).frame(width: 8, height: 8); Text(text) }
    }

    private func average(_ xs: [Double]) -> Double? {
        xs.isEmpty ? nil : xs.reduce(0, +) / Double(xs.count)
    }
}

// MARK: - Radar chart

struct FlavorRadar: View {
    struct Series: Identifiable {
        let id = UUID()
        var values: [FlavorAxis: Double]
        var color: Color
        var label: String = ""
        var dashed = false
    }

    let series: [Series]
    private let axes = FlavorAxis.allCases

    var body: some View {
        GeometryReader { geo in
            let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            let radius = min(geo.size.width, geo.size.height) / 2 - 28

            ZStack {
                // Grid rings
                ForEach(1...5, id: \.self) { ring in
                    polygon(center: center, radius: radius) { _ in Double(ring) }
                        .stroke(Theme.creamDeep, lineWidth: 1)
                }
                // Spokes
                ForEach(Array(axes.enumerated()), id: \.offset) { i, _ in
                    Path { p in
                        p.move(to: center)
                        p.addLine(to: point(i, value: 5, center: center, radius: radius))
                    }
                    .stroke(Theme.creamDeep, lineWidth: 1)
                }
                // Data
                ForEach(series) { s in
                    let shape = polygon(center: center, radius: radius) { s.values[$0] ?? 0 }
                    shape.fill(s.color.opacity(s.dashed ? 0.08 : 0.22))
                    shape.stroke(s.color, style: StrokeStyle(lineWidth: 2, lineJoin: .round, dash: s.dashed ? [5, 4] : []))
                }
                // Labels
                ForEach(Array(axes.enumerated()), id: \.offset) { i, axis in
                    Text(axis.label)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(Theme.bark)
                        .position(point(i, value: 6.1, center: center, radius: radius))
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Flavor profile")
        .accessibilityValue(series.last.map { s in
            axes.map { "\($0.label) \(String(format: "%.1f", s.values[$0] ?? 0))" }.joined(separator: ", ")
        } ?? "")
    }

    private func point(_ index: Int, value: Double, center: CGPoint, radius: CGFloat) -> CGPoint {
        let angle = (Double(index) / Double(axes.count)) * 2 * .pi - .pi / 2
        let r = radius * CGFloat(value / 5)
        return CGPoint(x: center.x + r * cos(angle), y: center.y + r * sin(angle))
    }

    private func polygon(center: CGPoint, radius: CGFloat, value: (FlavorAxis) -> Double) -> Path {
        Path { p in
            for (i, axis) in axes.enumerated() {
                let pt = point(i, value: value(axis), center: center, radius: radius)
                i == 0 ? p.move(to: pt) : p.addLine(to: pt)
            }
            p.closeSubpath()
        }
    }
}
