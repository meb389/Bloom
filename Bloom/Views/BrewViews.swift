import SwiftUI
import SwiftData

// MARK: - Journal

struct BrewListView: View {
    @Query(sort: \Brew.date, order: .reverse) private var brews: [Brew]
    @Query private var beans: [Bean]
    @Environment(\.modelContext) private var context
    @State private var showingAdd = false

    private var grouped: [(String, [Brew])] {
        let cal = Calendar.current
        let groups = Dictionary(grouping: brews) { cal.startOfDay(for: $0.date) }
        return groups.keys.sorted(by: >).map { day in
            let label: String
            if cal.isDateInToday(day) { label = "Today" }
            else if cal.isDateInYesterday(day) { label = "Yesterday" }
            else { label = day.formatted(.dateTime.weekday(.wide).month().day()) }
            return (label, groups[day]!)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    if brews.isEmpty {
                        EmptyStateView(symbol: "cup.and.saucer",
                                       title: "Your brew journal",
                                       message: beans.isEmpty
                                       ? "Start by adding some beans, then log each cup — settings, rating and how it tasted."
                                       : "Log a cup to track your recipe and how it tasted.")
                        Button(beans.isEmpty ? "Log a brew" : "Log your first brew") { showingAdd = true }
                            .buttonStyle(PrimaryButtonStyle())
                            .padding(.horizontal, 40)
                    } else {
                        ForEach(grouped, id: \.0) { label, items in
                            SectionHeader(title: label).padding(.top, 8)
                            ForEach(items) { brew in
                                NavigationLink(value: brew) { BrewRow(brew: brew) }
                                    .buttonStyle(.plain)
                                    .contextMenu {
                                        Button(role: .destructive) { context.delete(brew) } label: {
                                            Label("Delete", systemImage: "trash")
                                        }
                                    }
                            }
                        }
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .bloomScreen()
            .navigationTitle("Brews")
            .supportButton()
            .navigationDestination(for: Brew.self) { BrewDetailView(brew: $0) }
            .navigationDestination(for: Bean.self) { BeanDetailView(bean: $0) }
            .navigationDestination(for: Recipe.self) { RecipeDetailView(recipe: $0) }
            .navigationDestination(for: RecipeListRoute.self) { _ in RecipeListView() }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    // Pushed by value, like the rows inside it; mixing in an isPresented destination breaks their links.
                    NavigationLink(value: RecipeListRoute()) { Image(systemName: "book.closed") }
                        .accessibilityLabel("Recipes")
                }
                ToolbarItem(placement: .primaryAction) {
                    Button { showingAdd = true } label: { Image(systemName: "plus") }
                        .accessibilityLabel("Log a brew")
                }
            }
            .sheet(isPresented: $showingAdd) { BrewFormView(brew: nil) }
        }
    }
}

struct BrewRow: View {
    let brew: Brew
    var showBean = true

    var body: some View {
        HStack(spacing: 14) {
            if showBean {
                BeanThumbnail(data: brew.bean?.photoData, size: 56, corner: 12)
            } else {
                Image(systemName: Suggestions.methodSymbol(brew.method))
                    .font(.title3)
                    .foregroundStyle(Theme.moss)
                    .frame(width: 44, height: 44)
                    .background(Theme.sage.opacity(0.3), in: Circle())
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(showBean ? (brew.bean?.displayName ?? "Unknown beans")
                              : (brew.method.isEmpty ? "Brew" : brew.method))
                    .font(Theme.title(17))
                    .foregroundStyle(Theme.forestDark)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(summary)
                    .font(.subheadline)
                    .foregroundStyle(Theme.bark)
                    .lineLimit(1)
                if !brew.flavorNotes.isEmpty {
                    Text(brew.flavorNotes.prefix(3).joined(separator: " · "))
                        .font(.caption)
                        .foregroundStyle(Theme.moss)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 6) {
                if brew.stars > 0 { StarsDisplay(rating: brew.stars, size: 10, showsValue: true) }
                Text(brew.date.formatted(date: showBean ? .omitted : .abbreviated, time: .shortened))
                    .font(.caption2)
                    .foregroundStyle(Theme.bark)
            }
        }
        .card()
    }

    private var summary: String {
        var parts: [String] = []
        if showBean, !brew.method.isEmpty { parts.append(brew.method) }
        if let r = brew.ratioText { parts.append(r) }
        if !brew.grindSetting.isEmpty { parts.append("Grind \(brew.grindSetting)") }
        if let t = brew.brewTimeText { parts.append(t) }
        else if let sched = brew.style.summary(brew.schedule) { parts.append(sched) }
        return parts.isEmpty ? "No settings recorded" : parts.joined(separator: " · ")
    }
}

/// Compact display of a brew's dial-in numbers.
struct RecipeSummary: View {
    let brew: Brew

    var body: some View {
        let items: [(String, String)] = [
            ("Method", brew.method),
            ("Dose", brew.dose.map { "\($0.clean) g" } ?? ""),
            ("Water", brew.water.map { "\($0.clean) g" } ?? ""),
            ("Ratio", brew.ratioText ?? ""),
            ("Grind", brew.grindSetting),
            ("Grinder", brew.grinder),
            ("Temp", brew.waterTemp.map { "\($0.clean)°C" } ?? ""),
            ("Time", brew.brewTimeText ?? "")
        ]
        if items.allSatisfy({ $0.1.isEmpty }) {
            Text("No brew settings recorded").font(.subheadline).foregroundStyle(Theme.bark)
        } else {
            InfoGrid(items: items)
        }
    }
}

extension Double {
    var clean: String {
        truncatingRemainder(dividingBy: 1) == 0 ? String(format: "%.0f", self) : String(format: "%.1f", self)
    }
}

// MARK: - Detail

struct BrewDetailView: View {
    let brew: Brew
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    @State private var brewingAgain = false
    @State private var confirmDelete = false
    @State private var savingRecipe = false
    @State private var dialingIn = false
    /// Set to open Log a Brew with a dial-in change.
    @State private var brewingWithChange: DialInRequest?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let bean = brew.bean {
                    NavigationLink(value: bean) {
                        HStack(spacing: 14) {
                            BeanThumbnail(data: bean.photoData, size: 64)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(bean.displayName).font(Theme.title(22)).foregroundStyle(Theme.forestDark)
                                if !bean.subtitle.isEmpty {
                                    Text(bean.subtitle).font(.subheadline).foregroundStyle(Theme.bark)
                                }
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Theme.bark.opacity(0.5))
                        }
                    }
                    .buttonStyle(.plain)
                }

                HStack {
                    Text(brew.date.formatted(date: .complete, time: .shortened))
                        .font(.subheadline).foregroundStyle(Theme.bark)
                    Spacer()
                    if brew.stars > 0 { StarsDisplay(rating: brew.stars, size: 16, showsValue: true) }
                }

                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(title: "Recipe")
                    RecipeSummary(brew: brew)
                    if let recipe = brew.recipe {
                        NavigationLink(value: recipe) {
                            HStack(spacing: 6) {
                                Image(systemName: "book.closed")
                                Text("From your recipe **\(recipe.displayName)**")
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Theme.bark.opacity(0.5))
                            }
                            .font(.subheadline)
                            .foregroundStyle(Theme.moss)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .card()

                if !brew.schedule.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeader(title: brew.style.title)
                        PourScheduleSummary(schedule: brew.schedule, style: brew.style)
                    }
                    .card()
                }

                if brew.hasProfile || !brew.flavorNotes.isEmpty {
                    VStack(alignment: .leading, spacing: 14) {
                        SectionHeader(title: "Flavor")
                        if brew.hasProfile {
                            FlavorRadar(series: [.init(values: brew.profile.mapValues(Double.init),
                                                       color: Theme.forest)])
                                .frame(height: 220)
                        }
                        if !brew.flavorNotes.isEmpty {
                            FlowLayout { ForEach(brew.flavorNotes, id: \.self) { Chip(text: $0) } }
                        }
                    }
                    .card()
                }

                if !brew.notes.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeader(title: "Notes")
                        Text(brew.notes).foregroundStyle(Theme.forestDark)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card()
                }

                if let result = brew.dialInResult {
                    Label(result, systemImage: brew.stars > brew.dialInFromRating ? "chart.line.uptrend.xyaxis" : "dial.medium")
                        .font(.subheadline)
                        .foregroundStyle(Theme.moss)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .card()
                }

                if let tip = brew.savedDialInTip {
                    Button { dialingIn = true } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionHeader(title: "Next time")
                            Label(tip.instruction, systemImage: "dial.medium")
                                .font(.headline)
                                .foregroundStyle(Theme.forestDark)
                            Text("Log a Brew offers this change next time you brew these beans.")
                                .font(.footnote)
                                .foregroundStyle(Theme.bark)
                                .multilineTextAlignment(.leading)
                            HStack(spacing: 4) {
                                Text("See suggestion")
                                Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                            }
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Theme.forest)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .card()
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens the dial-in helper")
                }

                Button { brewingAgain = true } label: {
                    Label("Brew again with these settings", systemImage: "arrow.clockwise")
                }
                .buttonStyle(PrimaryButtonStyle())

                if brew.savedDialInTip == nil {
                    Button { dialingIn = true } label: {
                        Label("Help me dial in", systemImage: "dial.medium")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                    }
                    .foregroundStyle(Theme.forest)
                }
            }
            .padding()
        }
        .bloomScreen()
        .navigationTitle(brew.method.isEmpty ? "Brew" : brew.method)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                // Link only: a message alongside it replaces the link when people tap Copy.
                // The icon is a 256 px copy of the app icon (the AppIcon set can't be loaded as an Image).
                ShareLink(item: SharedBrew(brew).url,
                          preview: SharePreview(shareTitle, icon: Image("ShareIcon"))) {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel("Share this brew")
            }
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button { editing = true } label: { Label("Edit", systemImage: "pencil") }
                    Button { savingRecipe = true } label: { Label("Save as recipe", systemImage: "book.closed") }
                    Button(role: .destructive) { confirmDelete = true } label: { Label("Delete", systemImage: "trash") }
                } label: { Image(systemName: "ellipsis.circle") }
            }
        }
        .sheet(isPresented: $editing) { BrewFormView(brew: brew) }
        .sheet(isPresented: $savingRecipe) { RecipeFormView(recipe: nil, source: brew) }
        .sheet(isPresented: $brewingAgain) { BrewFormView(brew: nil, preselectedBean: brew.bean, template: brew) }
        .sheet(isPresented: $dialingIn) {
            DialInView(brew: brew) { change in
                dialingIn = false
                // Open Log a Brew once the dial-in sheet has gone.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { brewingWithChange = DialInRequest(change: change) }
            }
        }
        .sheet(item: $brewingWithChange) { request in
            BrewFormView(brew: nil, preselectedBean: brew.bean, template: brew, dialIn: request.change)
        }
        .confirmationDialog("Delete this brew?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                context.delete(brew)
                dismiss()
            }
        }
    }

    /// e.g. "Pour over · Ethiopia Guji"
    private var shareTitle: String {
        [brew.method.nonEmpty, brew.bean?.displayName].compactMap { $0 }.joined(separator: " · ")
            .nonEmpty ?? "A brew from Brew Journal"
    }
}

/// Opens Log a Brew with a dial-in change. An item, so the sheet always sees the change.
private struct DialInRequest: Identifiable {
    let id = UUID()
    let change: DialInChange
}

// MARK: - Form

struct BrewDraft {
    var date = Date()
    var bean: Bean?
    var recipe: Recipe?
    var method = "", grinder = "", grindSetting = "", notes = ""
    var dose: Double?, water: Double?
    var schedule = PourSchedule()
    var totalSeconds: Int?
    var rating: Double = 0   // 0 = not rated
    var profile: [FlavorAxis: Int] = [:]
    var flavorNotes: [String] = []
    /// The dial-in change this brew tries, and the rating it set out to improve.
    var dialInApplied: DialInChange?
    var dialInFromRating: Double = 0
    var dialInTip = ""
    /// The grind the previous brew used, for the "finer/coarser than last time" note. Not saved.
    var dialInFromGrind = ""

    init() {}

    init(_ b: Brew) {
        date = b.date; bean = b.bean; recipe = b.recipe; method = b.method; grinder = b.grinder
        grindSetting = b.grindSetting; notes = b.notes
        rating = b.stars; profile = b.profile; flavorNotes = b.flavorNotes
        dialInApplied = b.appliedDialIn; dialInFromRating = b.dialInFromRating; dialInTip = b.dialInTip
        copySettings(from: b)
    }

    /// Next brew after `previous`, with the dial-in helper's change filled in (or noted, for grind changes).
    mutating func brewAgain(from previous: Brew, with change: DialInChange) {
        bean = previous.bean
        copySettings(from: previous)
        recipe = previous.recipe
        change.apply(to: &self)
        dialInApplied = change
        dialInFromRating = previous.stars
        dialInFromGrind = previous.grindSetting.trimmed
    }

    /// Fills in a recipe someone shared. The grinder and grind setting are left for the
    /// user, since settings don't carry between grinders; the form shows the shared grind as a note.
    mutating func copySettings(from shared: SharedBrew) {
        method = shared.method
        dose = shared.d; water = shared.w
        schedule = shared.schedule
        totalSeconds = shared.s
    }

    /// Starts from a saved recipe and remembers it, so the brew links back to the recipe.
    mutating func use(_ r: Recipe) {
        recipe = r
        method = r.method; grinder = r.grinder; grindSetting = r.grindSetting
        dose = r.dose; water = r.water
        schedule = r.schedule
        if schedule.isEmpty, let t = r.waterTemp { schedule.bloom.temp = t }
        totalSeconds = r.brewSeconds
    }

    mutating func copySettings(from b: Brew) {
        method = b.method; grinder = b.grinder; grindSetting = b.grindSetting
        dose = b.dose; water = b.water
        schedule = b.schedule
        // Brews logged before pour schedules existed kept a single temperature.
        if schedule.isEmpty, let t = b.waterTemp { schedule.bloom.temp = t }
        totalSeconds = b.brewSeconds
    }

    var ratioText: String? {
        guard let dose, let water, dose > 0 else { return nil }
        return "1:\(String(format: "%.1f", water / dose))"
    }

    var style: BrewStyle { BrewStyle.forMethod(method) }

    var timingSummary: String? {
        let stages = style.summary(schedule)
        // Skip the total when it only repeats a time already in the summary (e.g. cold brew "Steep 16 h").
        let total = totalSeconds.flatMap { t -> String? in
            let shown = style.totalEntry.display(t)
            return stages?.contains(shown) == true ? nil : style.totalText(t)
        }
        let parts = [stages, total].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    func apply(to b: Brew) {
        b.date = date; b.bean = bean; b.recipe = recipe; b.method = method.trimmed; b.grinder = grinder.trimmed
        b.grindSetting = grindSetting.trimmed; b.notes = notes.trimmed
        b.dose = dose; b.water = water
        var cleaned = schedule
        cleaned.pulses = style.followingStages(schedule).filter { !$0.isEmpty }
        b.schedule = cleaned
        b.waterTemp = cleaned.leadTemp
        b.brewSeconds = totalSeconds
        b.dialInApplied = dialInApplied?.raw ?? ""
        b.dialInFromRating = dialInApplied == nil ? 0 : dialInFromRating
        b.dialInTip = dialInTip
        b.stars = rating; b.flavorNotes = flavorNotes
        for axis in FlavorAxis.allCases { b.set(axis, profile[axis] ?? 0) }
    }
}

struct BrewFormView: View {
    let brew: Brew?
    var preselectedBean: Bean? = nil
    var template: Brew? = nil
    /// A recipe from a shared link, to brew yourself.
    var shared: SharedBrew? = nil
    /// A saved recipe to start from.
    var startingRecipe: Recipe? = nil
    /// From the dial-in helper: brew `template` again with this change.
    var dialIn: DialInChange? = nil
    /// From "Try it as…" on a bean.
    var suggestion: MethodSuggestion? = nil

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Bean.createdAt, order: .reverse) private var beans: [Bean]
    @Query(sort: \Brew.date, order: .reverse) private var allBrews: [Brew]
    @Query(sort: \Recipe.name) private var recipes: [Recipe]
    @State private var draft = BrewDraft()
    @State private var loaded = false
    @State private var addingBean = false
    @State private var celebrating = false
    /// A new, low-rated brew just saved: offer the dial-in helper after the celebration.
    @State private var dialInBrew: Brew?
    @State private var restartingFromDialIn = false

    private var usedNotes: [String] {
        var counts: [String: Int] = [:]
        for b in allBrews { for n in b.flavorNotes { counts[n, default: 0] += 1 } }
        let used = counts.sorted { $0.value > $1.value }.map(\.key)
        return used + Suggestions.flavorNotes.filter { s in !used.contains(where: { $0.caseInsensitiveCompare(s) == .orderedSame }) }
    }

    private var previousGrinders: [String] {
        Array(Set(allBrews.map(\.grinder).filter { !$0.isEmpty })).sorted()
    }

    private var lastBrewOfBean: Brew? {
        guard let bean = draft.bean else { return nil }
        return bean.brews.filter { $0 !== brew }.max { $0.date < $1.date }
    }

    /// A fresh brew with nothing filled in from elsewhere yet.
    private var startingBlank: Bool {
        brew == nil && template == nil && shared == nil && startingRecipe == nil && suggestion == nil
            && draft.recipe == nil && draft.dialInApplied == nil
    }

    /// What to suggest for the chosen beans on a fresh brew, until a method is picked.
    private var methodSuggestion: MethodSuggestion? {
        guard startingBlank, draft.method.trimmed.isEmpty, let bean = draft.bean else { return nil }
        return MethodSuggestions.forBean(bean, allBrews: allBrews).first { !$0.isNew }
    }

    /// On a new brew: a gentle note when the bag's age doesn't suit the chosen method.
    private var agingNote: String? {
        guard brew == nil, let bean = draft.bean else { return nil }
        return Freshness.brewNote(method: draft.method, bean: bean, brews: allBrews, on: draft.date)
    }

    /// The settings footer: a dial-in reminder first, then a shared grind, then the usual hint.
    private var settingsFooter: String {
        if let change = draft.dialInApplied {
            if case .grind = change {
                let last = draft.dialInFromGrind
                return "Dial-in: \(change.instruction.lowercasedFirst) than last time\(last.isEmpty ? "" : " (\(last))"). Update the grind setting to match."
            }
            return change.fillsIn ? "Dial-in: \(change.instruction.lowercasedFirst). Already filled in." : "Dial-in: \(change.instruction.lowercasedFirst)."
        }
        if let grind = shared?.grindNote {
            return "Shared grind: \(grind). Grind settings differ between grinders, so start there and adjust to taste."
        }
        return "Fill in only what you measure."
    }

    var body: some View {
        NavigationStack {
            Form {
                Group {
                Section("Beans") {
                    Picker("Beans", selection: $draft.bean) {
                        Text("None").tag(Bean?.none)
                        ForEach(beans.filter { !$0.isFinished || $0 === draft.bean }) { bean in
                            Text(bean.displayName).tag(Optional(bean))
                        }
                    }
                    Button { addingBean = true } label: { Label("Add new beans", systemImage: "plus") }
                }

                if showsRecipeSection {
                    recipeSection
                }

                Section("Brew") {
                    SuggestingField(title: "Method", text: $draft.method, suggestions: Suggestions.methods)
                    DateField(title: "When", date: $draft.date, includesTime: true)
                    if let note = agingNote {
                        Label(note, systemImage: "calendar")
                            .font(.subheadline)
                            .foregroundStyle(Theme.bark)
                    }
                    if let s = methodSuggestion {
                        Button {
                            withAnimation { s.apply(to: &draft) }
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Label("Try it as \(s.method)", systemImage: "sparkles")
                                Text([s.summary, s.reason].filter { !$0.isEmpty }.joined(separator: " · "))
                                    .font(.subheadline)
                                    .foregroundStyle(Theme.bark)
                                    .lineLimit(2)
                            }
                        }
                    }
                }

                Section {
                    if let offer = lastDialIn {
                        let last = offer.brew, tip = offer.tip
                        Button {
                            withAnimation { draft.brewAgain(from: last, with: tip) }
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Label("Try your dial-in change", systemImage: "dial.medium")
                                Text("\(tip.instruction), from your last \(last.method.trimmed) brew (\(last.stars > 0 ? last.stars.starText : "unrated")).")
                                    .font(.subheadline)
                                    .foregroundStyle(Theme.bark)
                            }
                        }
                    }
                    NumberRow(title: "Dose", unit: "g", value: $draft.dose)
                    NumberRow(title: "Water / yield", unit: "g", value: $draft.water)
                    if let r = draft.ratioText {
                        LabeledContent("Ratio", value: r).foregroundStyle(Theme.moss)
                    }
                    SuggestingField(title: "Grinder", text: $draft.grinder, suggestions: previousGrinders)
                    TextField("Grind setting", text: $draft.grindSetting).roomyField()
                    NavigationLink {
                        PourScheduleView(style: draft.style, schedule: $draft.schedule, totalSeconds: $draft.totalSeconds)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(draft.style.title)
                            Text(draft.timingSummary ?? "Temps & times")
                                .font(.subheadline)
                                .foregroundStyle(draft.timingSummary == nil ? Theme.bark.opacity(0.6) : Theme.moss)
                                .lineLimit(2)
                        }
                        .padding(.vertical, 2)
                    }
                } header: {
                    Text("Settings")
                } footer: {
                    Text(settingsFooter)
                }

                Section("Rating") {
                    RatingSlider(rating: $draft.rating)
                        .padding(.vertical, 6)
                }

                Section("Flavor profile") {
                    ForEach(FlavorAxis.allCases) { axis in
                        FlavorAxisPicker(axis: axis, value: Binding(
                            get: { draft.profile[axis] ?? 0 },
                            set: { draft.profile[axis] = $0 }
                        ))
                        .padding(.vertical, 4)
                    }
                }

                Section("Tasting notes") {
                    TagPicker(selection: $draft.flavorNotes, suggestions: usedNotes)
                        .padding(.vertical, 6)
                }

                Section("Notes") {
                    TextField("What would you change next time?", text: $draft.notes, axis: .vertical).roomyField()
                        .lineLimit(3...8)
                }
                }
                .listRowBackground(Theme.creamLight)
            }
            .bloomScreen()
            .navigationTitle(brew == nil ? "Log a Brew" : "Edit Brew")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { SheetBarButton(title: "Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { SheetBarButton(title: "Save", bold: true, action: save) }
            }
            .sheet(isPresented: $addingBean) {
                // Select the bean as soon as it's saved.
                BeanFormView(bean: nil) { draft.bean = $0 }
            }
            .onAppear(perform: load)
        }
        .overlay {
            if celebrating {
                SaveCelebration.brew(stars: draft.rating, detail: celebrationDetail, offersDialIn: savedNeedsDialIn) {
                    finishCelebration()
                }
                .transition(.opacity)
            }
        }
        .sheet(item: $dialInBrew, onDismiss: {
            // "Brew again now" keeps this form open as a new brew; anything else closes it.
            if restartingFromDialIn { restartingFromDialIn = false } else { dismiss() }
        }) { saved in
            DialInView(brew: saved) { change in
                restartingFromDialIn = true
                var next = BrewDraft()
                next.brewAgain(from: saved, with: change)
                draft = next
                savedBrew = nil
                dialInBrew = nil
            }
        }
        .interactiveDismissDisabled(celebrating)
    }

    private var offersRecipes: Bool { !recipes.isEmpty || draft.recipe != nil }

    /// The last brew of these beans, when its settings are worth copying into a fresh brew.
    private var copyableLastBrew: Brew? {
        guard startingBlank, let last = lastBrewOfBean, last.method != "" || last.dose != nil else { return nil }
        return last
    }

    /// Once a method is chosen: the dial-in change saved on the last brew of these beans
    /// with that method, offered on a fresh brew (the advice is for that method).
    private var lastDialIn: (brew: Brew, tip: DialInChange)? {
        let method = draft.method.trimmed
        guard startingBlank, !method.isEmpty, let bean = draft.bean else { return nil }
        let last = bean.brews
            .filter { $0 !== brew && $0.method.trimmed.caseInsensitiveCompare(method) == .orderedSame }
            .max { $0.date < $1.date }
        guard let last, let tip = last.savedDialInTip else { return nil }
        return (last, tip)
    }

    private var showsRecipeSection: Bool {
        offersRecipes || copyableLastBrew != nil
    }

    /// New brews: picking a recipe fills in its settings. Edits: it only links the brew,
    /// so settings already recorded aren't overwritten.
    private var recipeSection: some View {
        Section {
            if offersRecipes {
                Menu {
                    ForEach(recipes) { recipe in
                        Button {
                            withAnimation {
                                if brew == nil { draft.use(recipe) } else { draft.recipe = recipe }
                            }
                        } label: {
                            Label(recipe.displayName, systemImage: draft.recipe === recipe ? "checkmark" : "book.closed")
                        }
                    }
                    if draft.recipe != nil {
                        Divider()
                        Button(role: .destructive) { withAnimation { draft.recipe = nil } } label: {
                            Label(brew == nil ? "Don't use a recipe" : "Unlink recipe", systemImage: "xmark")
                        }
                    }
                } label: {
                    HStack {
                        Label(draft.recipe?.displayName ?? "Start from a recipe", systemImage: "book.closed")
                            .foregroundStyle(draft.recipe == nil ? Theme.forest : Theme.forestDark)
                        Spacer()
                        Image(systemName: "chevron.up.chevron.down").font(.footnote).foregroundStyle(Theme.bark.opacity(0.6))
                    }
                }
            }
            if let last = copyableLastBrew {
                Button {
                    withAnimation { draft.copySettings(from: last) }
                } label: {
                    Label("Use last settings for these beans", systemImage: "arrow.clockwise")
                }
            }
        } header: {
            Text("Recipe")
        } footer: {
            if draft.recipe != nil {
                Text(brew == nil
                     ? "Settings are filled in from the recipe. Change anything for this brew; the recipe stays as it is."
                     : "Linking doesn't change this brew's settings.")
            }
        }
    }

    private var celebrationDetail: String {
        [draft.bean?.displayName, draft.method.trimmed.isEmpty ? nil : draft.method.trimmed]
            .compactMap { $0 }
            .joined(separator: " · ")
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let brew {
            draft = BrewDraft(brew)
        } else {
            // A shared brew's beans may not be in the library, so don't guess one.
            draft.bean = preselectedBean ?? (shared == nil ? beans.first(where: { !$0.isFinished }) : nil)
            if let startingRecipe { draft.use(startingRecipe) }
            else if let template {
                draft.copySettings(from: template)
                // "Brew again" keeps the recipe the earlier brew started from.
                draft.recipe = template.recipe
            }
            else if let shared { draft.copySettings(from: shared) }
            else if let suggestion { suggestion.apply(to: &draft) }
            if let dialIn, let template { draft.brewAgain(from: template, with: dialIn) }
        }
    }

    @State private var savedBrew: Brew?

    private var savedNeedsDialIn: Bool { savedBrew.map(DialIn.shouldOffer) ?? false }

    private func finishCelebration() {
        if let saved = savedBrew, DialIn.shouldOffer(after: saved) {
            withAnimation { celebrating = false }
            dialInBrew = saved
        } else {
            dismiss()
        }
    }

    private func save() {
        let target = brew ?? Brew()
        if brew == nil { context.insert(target) }
        draft.apply(to: target)
        if brew == nil {
            savedBrew = target
            // New brews get a short celebration; edits just close.
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            withAnimation(.easeOut(duration: 0.25)) { celebrating = true }
        } else {
            dismiss()
        }
    }
}
