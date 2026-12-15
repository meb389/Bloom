import SwiftUI
import SwiftData

// MARK: - Library

struct BeanLibraryView: View {
    @Query(sort: \Bean.createdAt, order: .reverse) private var beans: [Bean]
    @State private var search = ""
    @State private var filter: Filter = .all
    @State private var showingAdd = false

    enum Filter: String, CaseIterable, Identifiable {
        case all = "All", inRotation = "On Shelf", favorites = "Favorites", finished = "Finished"
        var id: String { rawValue }
    }

    private var filtered: [Bean] {
        beans.filter { bean in
            let passes: Bool = switch filter {
            case .all: true
            case .inRotation: !bean.isFinished
            case .favorites: bean.isFavorite
            case .finished: bean.isFinished
            }
            guard passes else { return false }
            guard !search.isEmpty else { return true }
            let hay = [bean.name, bean.roaster, bean.origin, bean.region, bean.process, bean.varietal]
                + bean.tastingNotes
            return hay.contains { $0.localizedCaseInsensitiveContains(search) }
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    Picker("Filter", selection: $filter) {
                        ForEach(Filter.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .padding(.bottom, 4)

                    if beans.isEmpty {
                        EmptyStateView(symbol: "leaf",
                                       title: "Your bean library",
                                       message: "Add the coffees you buy. Snap a photo of the bag and fill in as much or as little as you like.")
                        Button("Add your first beans") { showingAdd = true }
                            .buttonStyle(PrimaryButtonStyle())
                            .padding(.horizontal, 40)
                    } else if filtered.isEmpty {
                        EmptyStateView(symbol: "magnifyingglass", title: "Nothing here",
                                       message: "No beans match this filter.")
                    } else {
                        ForEach(filtered) { bean in
                            VStack(spacing: 12) {
                                NavigationLink(value: bean) { BeanRow(bean: bean) }
                                    .buttonStyle(.plain)
                                if bean.isNearlyEmpty {
                                    Divider().overlay(Theme.creamDeep)
                                    FinishBagBar(bean: bean)
                                }
                            }
                            .card()
                            .opacity(bean.isFinished ? 0.75 : 1)
                        }
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .bloomScreen()
            .navigationTitle("Beans")
            .supportButton()
            .searchable(text: $search, prompt: "Search roaster, origin, notes")
            .navigationDestination(for: Bean.self) { BeanDetailView(bean: $0) }
            .navigationDestination(for: Brew.self) { BrewDetailView(brew: $0) }
            .navigationDestination(for: Recipe.self) { RecipeDetailView(recipe: $0) }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { showingAdd = true } label: { Image(systemName: "plus") }
                        .accessibilityLabel("Add beans")
                }
            }
            .sheet(isPresented: $showingAdd) { BeanFormView(bean: nil) }
        }
    }
}

struct BeanRow: View {
    let bean: Bean

    var body: some View {
        HStack(spacing: 14) {
            BeanThumbnail(data: bean.photoData, size: 68)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(bean.displayName)
                        .font(Theme.title(18))
                        .foregroundStyle(Theme.forestDark)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    if bean.isFavorite {
                        Image(systemName: "heart.fill").font(.caption).foregroundStyle(Theme.moss)
                    }
                }
                if !bean.subtitle.isEmpty {
                    Text(bean.subtitle).font(.subheadline).foregroundStyle(Theme.bark).lineLimit(1)
                }
                HStack(spacing: 8) {
                    if let avg = bean.averageRating { StarsDisplay(rating: avg, showsValue: true) }
                    Text("\(bean.brews.count) brew\(bean.brews.count == 1 ? "" : "s")")
                        .font(.caption).foregroundStyle(Theme.bark)
                        .lineLimit(1).fixedSize()
                }
                // Status badges get their own line so they never squeeze the rating row on narrow phones.
                if bean.isFinished {
                    Text("Finished").font(.caption.weight(.semibold))
                        .lineLimit(1).fixedSize()
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Theme.creamDeep, in: Capsule())
                        .foregroundStyle(Theme.bark)
                } else if bean.isRunningLow, let left = bean.brewsLeftText {
                    RunningLowBadge(text: left)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Theme.bark.opacity(0.5))
        }
        .contentShape(Rectangle())
    }
}

/// Small honey-colored tag for bags with only a few brews left.
struct RunningLowBadge: View {
    let text: String

    var body: some View {
        Label(text, systemImage: "hourglass")
            .font(.caption.weight(.semibold))
            .labelStyle(.titleAndIcon)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(Theme.honey.opacity(0.18), in: Capsule())
            .foregroundStyle(Theme.honey.mix(with: Theme.forestDark, by: 0.35))
            .accessibilityLabel("Running low. \(text)")
    }
}

/// Shown under a bean in the library when its bag is nearly empty.
struct FinishBagBar: View {
    let bean: Bean

    var body: some View {
        HStack(spacing: 12) {
            Text("Finished this bag?")
                .font(.subheadline)
                .foregroundStyle(Theme.bark)
            Spacer(minLength: 0)
            Button {
                withAnimation(.easeOut(duration: 0.25)) { bean.isFinished = true }
            } label: {
                Label("Mark finished", systemImage: "checkmark.circle")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .fixedSize()
                    .padding(.horizontal, 12).padding(.vertical, 7)
                    .background(Theme.forest, in: Capsule())
                    .foregroundStyle(Theme.creamLight)
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Detail

struct BeanDetailView: View {
    @Bindable var bean: Bean
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    @State private var logging = false
    @State private var confirmDelete = false
    @State private var correctingGrams = false
    @State private var gramsLeftText = ""

    private var sortedBrews: [Brew] { bean.brews.sorted { $0.date > $1.date } }
    @Query private var allBrews: [Brew]
    @State private var trying: MethodSuggestion?

    private var suggestions: [MethodSuggestion] { MethodSuggestions.forBean(bean, allBrews: allBrews) }

    /// How fresh the bag is, from its roast date.
    private func freshnessCard(_ fresh: Freshness.Status) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "calendar")
                .foregroundStyle(Theme.moss)
                .frame(width: 22)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 3) {
                Text(fresh.headline).font(.headline).foregroundStyle(Theme.forestDark)
                Text(fresh.detail).font(.subheadline).foregroundStyle(Theme.bark)
                    .fixedSize(horizontal: false, vertical: true)
                Text(fresh.source)
                    .font(.caption).foregroundStyle(Theme.bark.opacity(0.7))
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
        .accessibilityElement(children: .combine)
    }

    /// Methods to try with these beans, each with starting settings and why.
    private var tryItAs: some View {
        VStack(alignment: .leading, spacing: 4) {
            SectionHeader(title: "Try it as…")
            ForEach(Array(suggestions.enumerated()), id: \.element.id) { i, s in
                if i > 0 { Divider().overlay(Theme.creamDeep) }
                Button { trying = s } label: {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: s.isNew ? "sparkles" : "cup.and.saucer")
                            .foregroundStyle(Theme.moss)
                            .frame(width: 22)
                            .padding(.top, 2)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(s.method).font(.headline).foregroundStyle(Theme.forestDark)
                            if !s.summary.isEmpty {
                                Text(s.summary).font(.subheadline).foregroundStyle(Theme.moss)
                            }
                            Text(s.reason).font(.subheadline).foregroundStyle(Theme.bark)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Theme.bark.opacity(0.5))
                            .padding(.top, 4)
                    }
                    .padding(.vertical, 10)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
        .sheet(item: $trying) { s in
            BrewFormView(brew: nil, preselectedBean: bean, suggestion: s)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let data = bean.photoData, let ui = UIImage(data: data) {
                    Image(uiImage: ui)
                        .resizable().scaledToFill()
                        .frame(height: 260).frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(bean.displayName).font(Theme.title(30)).foregroundStyle(Theme.forestDark)
                    if !bean.subtitle.isEmpty {
                        Text(bean.subtitle).foregroundStyle(Theme.bark)
                    }
                }

                stats

                if !bean.isFinished, let fresh = Freshness.status(bean, brews: allBrews) { freshnessCard(fresh) }

                if bean.bagSize != nil, !bean.isFinished { bagCard }

                if !bean.tastingNotes.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeader(title: "Roaster's notes")
                        FlowLayout { ForEach(bean.tastingNotes, id: \.self) { Chip(text: $0) } }
                    }
                }

                let details: [(String, String)] = [
                    ("Roaster", bean.roaster), ("Origin", bean.origin), ("Region", bean.region),
                    ("Producer", bean.producer), ("Varietal", bean.varietal), ("Process", bean.process),
                    ("Roast", bean.roastLevel), ("Altitude", bean.altitude),
                    ("Roasted", bean.roastDate.map { $0.formatted(date: .abbreviated, time: .omitted) } ?? "")
                ]
                if details.contains(where: { !$0.1.isEmpty }) {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeader(title: "Details")
                        InfoGrid(items: details)
                    }
                    .card()
                }

                if !bean.notes.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeader(title: "Notes")
                        Text(bean.notes).foregroundStyle(Theme.forestDark)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card()
                }

                if let best = bean.bestBrew { bestRecipe(best) }

                if !bean.isFinished, !suggestions.isEmpty { tryItAs }

                Button { logging = true } label: {
                    Label("Log a brew", systemImage: "plus")
                }
                .buttonStyle(PrimaryButtonStyle())

                if !sortedBrews.isEmpty {
                    SectionHeader(title: "Brews")
                    ForEach(sortedBrews) { brew in
                        NavigationLink(value: brew) { BrewRow(brew: brew, showBean: false) }
                            .buttonStyle(.plain)
                    }
                }
            }
            .padding()
        }
        .bloomScreen()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button { bean.isFavorite.toggle() } label: {
                    Image(systemName: bean.isFavorite ? "heart.fill" : "heart")
                }
                .accessibilityLabel(bean.isFavorite ? "Unfavorite" : "Favorite")
                Menu {
                    Button { editing = true } label: { Label("Edit", systemImage: "pencil") }
                    Button { bean.isFinished.toggle() } label: {
                        Label(bean.isFinished ? "Back on the shelf" : "Mark bag finished",
                              systemImage: bean.isFinished ? "arrow.uturn.backward" : "checkmark.circle")
                    }
                    if bean.bagSize != nil {
                        Button { withAnimation { bean.startNewBag() } } label: {
                            Label("Start a new bag", systemImage: "arrow.clockwise")
                        }
                    }
                    Button(role: .destructive) { confirmDelete = true } label: { Label("Delete", systemImage: "trash") }
                } label: { Image(systemName: "ellipsis.circle") }
            }
        }
        .sheet(isPresented: $editing) { BeanFormView(bean: bean) }
        .alert("How much is left?", isPresented: $correctingGrams) {
            TextField("Grams", text: $gramsLeftText).keyboardType(.decimalPad)
            Button("Save") {
                let g = Double(gramsLeftText.replacingOccurrences(of: ",", with: ".").trimmed)
                if let g { withAnimation { bean.correctGramsLeft(g) } }
            }
            if bean.bagGramsCorrected != nil {
                Button("Use the estimate") { withAnimation { bean.clearGramsCorrection() } }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Weigh the bag or make a guess, in grams. Brews you log from now on are taken off this amount.")
        }
        .sheet(isPresented: $logging) { BrewFormView(brew: nil, preselectedBean: bean) }
        .confirmationDialog("Delete these beans and all their brews?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                context.delete(bean)
                dismiss()
            }
        }
    }

    private var stats: some View {
        HStack(spacing: 0) {
            stat(value: "\(bean.brews.count)", label: "Brews")
            Divider().frame(height: 32)
            stat(value: bean.averageRating.map { String(format: "%.1f", $0) } ?? "–", label: "Avg rating")
            Divider().frame(height: 32)
            stat(value: bean.lastBrewed.map { $0.formatted(.relative(presentation: .named)) } ?? "–",
                 label: "Last brewed")
        }
        .card()
    }

    private var bagCard: some View {
        let size = bean.bagSize ?? 0
        let left = bean.gramsLeft ?? size
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                SectionHeader(title: "Bag")
                Spacer()
                Button {
                    gramsLeftText = left.rounded().clean
                    correctingGrams = true
                } label: {
                    HStack(spacing: 6) {
                        Text("\(left.rounded().clean) of \(size.clean) g left")
                        Image(systemName: "pencil").font(.caption.weight(.semibold)).foregroundStyle(Theme.moss)
                    }
                    .font(.subheadline).foregroundStyle(Theme.forestDark)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(left.rounded().clean) of \(size.clean) grams left")
                .accessibilityHint("Correct how much is left")
            }
            ProgressView(value: size > 0 ? min(1, left / size) : 0)
                .tint(bean.isRunningLow ? Theme.honey : Theme.moss)
            Text(bean.brewsLeftText ?? "Log a brew with a dose to estimate how many brews are left.")
                .font(.subheadline)
                .foregroundStyle(bean.isRunningLow ? Theme.forestDark : Theme.bark)
            if bean.isNearlyEmpty {
                Button {
                    withAnimation { bean.isFinished = true }
                } label: {
                    Label("Mark bag finished", systemImage: "checkmark.circle")
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.top, 2)
            }
        }
        .card()
    }

    private func stat(value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(Theme.title(20)).foregroundStyle(Theme.forest).lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(.caption).foregroundStyle(Theme.bark)
        }
        .frame(maxWidth: .infinity)
    }

    private func bestRecipe(_ brew: Brew) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                SectionHeader(title: "Your best recipe")
                Spacer()
                StarsDisplay(rating: brew.stars, showsValue: true)
            }
            RecipeSummary(brew: brew)
        }
        .card()
    }
}

// MARK: - Form (add & edit; every field optional)

struct BeanDraft {
    var name = "", roaster = "", origin = "", region = "", producer = ""
    var varietal = "", process = "", roastLevel = "", altitude = "", notes = ""
    var hasRoastDate = false
    var roastDate = Date()
    var tastingNotes: [String] = []
    var photoData: Data?
    var bagSize: Double?

    init() {}

    init(_ b: Bean) {
        name = b.name; roaster = b.roaster; origin = b.origin; region = b.region
        producer = b.producer; varietal = b.varietal; process = b.process
        roastLevel = b.roastLevel; altitude = b.altitude; notes = b.notes
        tastingNotes = b.tastingNotes; photoData = b.photoData
        if let d = b.roastDate { hasRoastDate = true; roastDate = d }
        bagSize = b.bagSize
    }

    func apply(to b: Bean) {
        b.name = name.trimmed; b.roaster = roaster.trimmed; b.origin = origin.trimmed
        b.region = region.trimmed; b.producer = producer.trimmed; b.varietal = varietal.trimmed
        b.process = process.trimmed; b.roastLevel = roastLevel.trimmed; b.altitude = altitude.trimmed
        b.notes = notes.trimmed; b.tastingNotes = tastingNotes; b.photoData = photoData
        b.roastDate = hasRoastDate ? roastDate : nil
        let newSize = bagSize.flatMap { $0 > 0 ? $0 : nil }
        if newSize != b.bagSize { b.clearGramsCorrection() }   // a new bag size starts the count fresh
        b.bagSize = newSize
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

struct BeanFormView: View {
    let bean: Bean?
    /// Called with the saved bean, e.g. so the brew form can select a bean it just created.
    var onSave: ((Bean) -> Void)? = nil
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var allBeans: [Bean]
    @State private var draft = BeanDraft()
    @State private var loaded = false
    @State private var celebrating: Bean?

    private func previous(_ key: KeyPath<Bean, String>) -> [String] {
        Array(Set(allBeans.map { $0[keyPath: key] }.filter { !$0.isEmpty })).sorted()
    }

    var body: some View {
        NavigationStack {
            Form {
                Group {
                Section {
                    PhotoField(data: $draft.photoData)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }

                Section {
                    TextField("Name (e.g. Ethiopia Guji)", text: $draft.name).roomyField()
                    SuggestingField(title: "Roaster", text: $draft.roaster, suggestions: previous(\.roaster))
                } footer: {
                    Text("Every field is optional — save whenever you like.")
                }

                Section("Origin") {
                    SuggestingField(title: "Country", text: $draft.origin, suggestions: previous(\.origin))
                    TextField("Region", text: $draft.region).roomyField()
                    TextField("Farm / producer", text: $draft.producer).roomyField()
                    TextField("Varietal", text: $draft.varietal).roomyField()
                    TextField("Altitude", text: $draft.altitude).roomyField()
                }

                Section("Roast") {
                    SuggestingField(title: "Process", text: $draft.process, suggestions: Suggestions.processes)
                    SuggestingField(title: "Roast level", text: $draft.roastLevel, suggestions: Suggestions.roastLevels)
                    Toggle("Roast date", isOn: $draft.hasRoastDate.animation())
                    if draft.hasRoastDate {
                        DateField(title: "Roasted on", date: $draft.roastDate, range: ...Date())
                    }
                }

                Section {
                    NumberRow(title: "Bag size", unit: "g", value: $draft.bagSize)
                } header: {
                    Text("Bag")
                } footer: {
                    Text("Optional. Each brew's dose is taken off this to estimate how many brews are left.")
                }

                Section("Roaster's tasting notes") {
                    TagPicker(selection: $draft.tastingNotes, suggestions: Suggestions.flavorNotes)
                        .padding(.vertical, 6)
                }

                Section("Notes") {
                    TextField("Anything else worth remembering", text: $draft.notes, axis: .vertical).roomyField()
                        .lineLimit(3...8)
                }
                }
                .listRowBackground(Theme.creamLight)
            }
            .bloomScreen()
            .navigationTitle(bean == nil ? "New Beans" : "Edit Beans")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { SheetBarButton(title: "Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { SheetBarButton(title: "Save", bold: true, action: save) }
            }
            .onAppear {
                guard !loaded else { return }
                if let bean { draft = BeanDraft(bean) }
                loaded = true
            }
        }
        .overlay {
            if let saved = celebrating {
                SaveCelebration.beans(photo: saved.photoData,
                                      detail: [saved.displayName, saved.subtitle].filter { !$0.isEmpty }.joined(separator: " · ")) {
                    dismiss()
                }
                .transition(.opacity)
            }
        }
        .interactiveDismissDisabled(celebrating != nil)
    }

    private func save() {
        let target = bean ?? Bean()
        draft.apply(to: target)
        if bean == nil { context.insert(target) }
        onSave?(target)
        if bean == nil {
            // New beans get a short celebration; edits just close.
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            withAnimation(.easeOut(duration: 0.25)) { celebrating = target }
        } else {
            dismiss()
        }
    }
}
