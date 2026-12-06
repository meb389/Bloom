import SwiftUI
import SwiftData

// MARK: - List

/// Navigation value for the recipe list.
struct RecipeListRoute: Hashable {}

/// Saved recipes, reached from the book button on the Brews tab.
struct RecipeListView: View {
    @Query private var recipes: [Recipe]
    @Environment(\.modelContext) private var context
    @State private var creating = false

    /// Most recently used first; never-used recipes by when they were made.
    private var sorted: [Recipe] {
        recipes.sorted { ($0.lastUsed ?? $0.createdAt) > ($1.lastUsed ?? $1.createdAt) }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                if recipes.isEmpty {
                    EmptyStateView(symbol: "book.closed",
                                   title: "Your recipes",
                                   message: "Save the settings you love and reuse them with any beans. Open a brew and choose Save as recipe from its ⋯ menu, or create one here.")
                    Button("New recipe") { creating = true }
                        .buttonStyle(PrimaryButtonStyle())
                        .padding(.horizontal, 40)
                } else {
                    ForEach(sorted) { recipe in
                        NavigationLink(value: recipe) { RecipeRow(recipe: recipe) }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button(role: .destructive) { context.delete(recipe) } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                    }
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 24)
        }
        .bloomScreen()
        .navigationTitle("Recipes")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { creating = true } label: { Image(systemName: "plus") }
                    .accessibilityLabel("New recipe")
            }
        }
        .sheet(isPresented: $creating) { RecipeFormView(recipe: nil) }
    }
}

struct RecipeRow: View {
    let recipe: Recipe

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: Suggestions.methodSymbol(recipe.method))
                .font(.title3)
                .foregroundStyle(Theme.moss)
                .frame(width: 44, height: 44)
                .background(Theme.sage.opacity(0.3), in: Circle())
            VStack(alignment: .leading, spacing: 4) {
                Text(recipe.displayName)
                    .font(Theme.title(17))
                    .foregroundStyle(Theme.forestDark)
                    .lineLimit(1)
                Text(recipe.summary)
                    .font(.subheadline)
                    .foregroundStyle(Theme.bark)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 6) {
                if let avg = recipe.averageRating { StarsDisplay(rating: avg, size: 10, showsValue: true) }
                Text(recipe.brews.isEmpty ? "Not brewed yet"
                     : "\(recipe.brews.count) brew\(recipe.brews.count == 1 ? "" : "s")")
                    .font(.caption2)
                    .foregroundStyle(Theme.bark)
            }
        }
        .card()
    }
}

// MARK: - Detail

struct RecipeDetailView: View {
    let recipe: Recipe
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    @State private var brewing = false
    @State private var confirmDelete = false

    private var sortedBrews: [Brew] { recipe.brews.sorted { $0.date > $1.date } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(recipe.displayName).font(Theme.title(26)).foregroundStyle(Theme.forestDark)
                    if let avg = recipe.averageRating {
                        HStack(spacing: 6) {
                            StarsDisplay(rating: avg, size: 14, showsValue: true)
                            Text("average of \(recipe.ratedBrews.count) rated brew\(recipe.ratedBrews.count == 1 ? "" : "s")")
                                .font(.caption).foregroundStyle(Theme.bark)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(title: "Recipe")
                    let items: [(String, String)] = [
                        ("Method", recipe.method),
                        ("Dose", recipe.dose.map { "\($0.clean) g" } ?? ""),
                        ("Water", recipe.water.map { "\($0.clean) g" } ?? ""),
                        ("Ratio", recipe.ratioText ?? ""),
                        ("Grind", recipe.grindSetting),
                        ("Grinder", recipe.grinder),
                        ("Temp", (recipe.schedule.leadTemp ?? recipe.waterTemp).map { "\($0.clean)°C" } ?? ""),
                        ("Time", recipe.brewTimeText ?? ""),
                    ]
                    if items.allSatisfy({ $0.1.isEmpty }) {
                        Text("No settings yet. Tap Edit to add them.").font(.subheadline).foregroundStyle(Theme.bark)
                    } else {
                        InfoGrid(items: items)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .card()

                if !recipe.schedule.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeader(title: recipe.style.title)
                        PourScheduleSummary(schedule: recipe.schedule, style: recipe.style)
                    }
                    .card()
                }

                if !recipe.notes.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeader(title: "Notes")
                        Text(recipe.notes).foregroundStyle(Theme.forestDark)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card()
                }

                Button { brewing = true } label: {
                    Label("Brew with this recipe", systemImage: "cup.and.saucer")
                }
                .buttonStyle(PrimaryButtonStyle())

                if !sortedBrews.isEmpty {
                    SectionHeader(title: "Brewed with this recipe").padding(.top, 6)
                    ForEach(sortedBrews) { brew in
                        NavigationLink(value: brew) { BrewRow(brew: brew) }
                            .buttonStyle(.plain)
                    }
                }
            }
            .padding()
        }
        .bloomScreen()
        .navigationTitle("Recipe")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                // Same link as a shared brew; notes stay private.
                ShareLink(item: SharedBrew(recipe).url,
                          preview: SharePreview("\(recipe.displayName) · a Brew Journal recipe", icon: Image("ShareIcon"))) {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel("Share this recipe")
            }
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button { editing = true } label: { Label("Edit", systemImage: "pencil") }
                    Button(role: .destructive) { confirmDelete = true } label: { Label("Delete", systemImage: "trash") }
                } label: { Image(systemName: "ellipsis.circle") }
            }
        }
        .sheet(isPresented: $editing) { RecipeFormView(recipe: recipe) }
        .sheet(isPresented: $brewing) { BrewFormView(brew: nil, startingRecipe: recipe) }
        .confirmationDialog("Delete this recipe?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                context.delete(recipe)
                dismiss()
            }
        } message: {
            Text("Brews made with it stay in your journal.")
        }
    }
}

// MARK: - Form

struct RecipeDraft {
    var name = "", method = "", grinder = "", grindSetting = "", notes = ""
    var dose: Double?, water: Double?
    var schedule = PourSchedule()
    var totalSeconds: Int?

    init() {}

    init(_ r: Recipe) {
        name = r.name; method = r.method; grinder = r.grinder; grindSetting = r.grindSetting
        notes = r.notes; dose = r.dose; water = r.water
        schedule = r.schedule
        if schedule.isEmpty, let t = r.waterTemp { schedule.bloom.temp = t }
        totalSeconds = r.brewSeconds
    }

    /// A brew's settings, without its beans or tasting results.
    init(brew b: Brew) {
        method = b.method; grinder = b.grinder; grindSetting = b.grindSetting
        dose = b.dose; water = b.water
        schedule = b.schedule
        if schedule.isEmpty, let t = b.waterTemp { schedule.bloom.temp = t }
        totalSeconds = b.brewSeconds
    }

    /// Settings from a shared link. The grind goes in the notes, since it won't match another grinder.
    init(shared: SharedBrew) {
        name = shared.isRecipe ? shared.recipeName : ""
        method = shared.method
        dose = shared.d; water = shared.w
        schedule = shared.schedule
        totalSeconds = shared.s
        if let grind = shared.grindNote { notes = "Shared grind: \(grind)." }
    }

    var style: BrewStyle { BrewStyle.forMethod(method) }

    var ratioText: String? {
        guard let dose, let water, dose > 0 else { return nil }
        return "1:\(String(format: "%.1f", water / dose))"
    }

    var timingSummary: String? {
        let stages = style.summary(schedule)
        let total = totalSeconds.flatMap { t -> String? in
            let shown = style.totalEntry.display(t)
            return stages?.contains(shown) == true ? nil : style.totalText(t)
        }
        let parts = [stages, total].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    func apply(to r: Recipe) {
        r.name = name.trimmed; r.method = method.trimmed; r.grinder = grinder.trimmed
        r.grindSetting = grindSetting.trimmed; r.notes = notes.trimmed
        r.dose = dose; r.water = water
        var cleaned = schedule
        cleaned.pulses = style.followingStages(schedule).filter { !$0.isEmpty }
        r.schedule = cleaned
        r.waterTemp = cleaned.leadTemp
        r.brewSeconds = totalSeconds
    }
}

/// Create or edit a recipe. With `source`, starts from that brew's settings and links the brew to the new recipe.
/// With `shared`, starts from a brew or recipe someone sent.
struct RecipeFormView: View {
    let recipe: Recipe?
    var source: Brew? = nil
    var shared: SharedBrew? = nil
    /// Called with the new or edited recipe after saving.
    var onSave: ((Recipe) -> Void)? = nil

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var allBrews: [Brew]
    @State private var draft = RecipeDraft()
    @State private var loaded = false
    @FocusState private var nameFocused: Bool

    private var previousGrinders: [String] {
        Array(Set(allBrews.map(\.grinder).filter { !$0.isEmpty })).sorted()
    }

    private var canSave: Bool { !draft.name.trimmed.isEmpty }

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    Section {
                        TextField("Name (e.g. My 1:2 espresso)", text: $draft.name)
                            .focused($nameFocused)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .rowWideTap { nameFocused = true }
                        SuggestingField(title: "Method", text: $draft.method, suggestions: Suggestions.methods)
                    } footer: {
                        if source != nil {
                            Text("Settings are copied from this brew. Your beans and tasting notes aren't part of the recipe.")
                        } else if shared != nil {
                            Text("Settings are copied from the shared brew. Beans and tasting notes aren't part of the recipe.")
                        }
                    }

                    Section {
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
                        Text("Fill in only what you measure.")
                    }

                    Section("Notes") {
                        TextField("Tips, e.g. swirl after the bloom", text: $draft.notes, axis: .vertical)
                            .roomyField()
                            .lineLimit(3...8)
                    }
                }
                .listRowBackground(Theme.creamLight)
            }
            .bloomScreen()
            .navigationTitle(recipe == nil ? "New Recipe" : "Edit Recipe")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { SheetBarButton(title: "Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    // Not .disabled: a toolbar button that just became enabled can miss its first tap.
                    SheetBarButton(title: "Save", bold: true, action: save)
                        .opacity(canSave ? 1 : 0.45)
                        .accessibilityHint(canSave ? "" : "Add a name first")
                }
            }
            .onAppear(perform: load)
            .task {
                // Focus the name once the sheet has finished sliding up; any earlier is ignored.
                guard recipe == nil else { return }
                try? await Task.sleep(for: .milliseconds(500))
                nameFocused = true
            }
        }
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let recipe {
            draft = RecipeDraft(recipe)
        } else if let source {
            draft = RecipeDraft(brew: source)
        } else if let shared {
            draft = RecipeDraft(shared: shared)
        }
    }

    /// Ends editing first, so text still in the keyboard reaches the draft, then saves.
    private func save() {
        nameFocused = false
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        DispatchQueue.main.async(execute: commit)
    }

    private func commit() {
        guard canSave else { return }
        let target = recipe ?? Recipe()
        if recipe == nil { context.insert(target) }
        draft.apply(to: target)
        // The brew it was saved from counts as made with it.
        if recipe == nil, let source, source.recipe == nil { source.recipe = target }
        onSave?(target)
        dismiss()
    }
}
