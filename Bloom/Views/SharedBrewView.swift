import SwiftUI
import SwiftData

/// A link someone opened, waiting to be shown.
struct IncomingShare: Identifiable {
    let id = UUID()
    let result: Result<SharedBrew, SharedBrew.LinkError>
}

/// Preview of a brew someone shared. Nothing is added to the journal or library
/// until the user picks "Brew this" or "Add beans to library".
struct SharedBrewView: View {
    let incoming: IncomingShare

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                switch incoming.result {
                case .success(let shared): SharedBrewContent(shared: shared, close: { dismiss() })
                case .failure(let error): SharedBrewError(error: error)
                }
            }
            .bloomScreen()
            .navigationTitle("Shared brew")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { SheetBarButton(title: "Close") { dismiss() } }
            }
        }
    }
}

private struct SharedBrewContent: View {
    let shared: SharedBrew
    let close: () -> Void

    @Environment(\.modelContext) private var context
    @Query private var beans: [Bean]
    @Query private var brews: [Brew]
    @State private var addedBean: Bean?
    @State private var askingToAddBean = false
    /// Set to open Log a Brew. An item (not a flag) so the sheet always sees the chosen bean.
    @State private var brewRequest: BrewRequest?
    @State private var brewCountBeforeForm = 0

    private var libraryBean: Bean? { addedBean ?? shared.matchingBean(in: beans) }
    private var hasBean: Bool { shared.b != nil }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header

                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(title: "Recipe")
                    InfoGrid(items: [
                        ("Method", shared.method),
                        ("Dose", shared.d.map { "\($0.clean) g" } ?? ""),
                        ("Water", shared.w.map { "\($0.clean) g" } ?? ""),
                        ("Ratio", shared.ratioText ?? ""),
                        ("Temp", shared.t.map { "\($0.clean)°C" } ?? ""),
                        ("Time", shared.brewTimeText ?? ""),
                    ])
                    if let grind = shared.grindNote {
                        Label {
                            Text("Ground at **\(grind)**. Settings differ between grinders, so use it as a starting point.")
                        } icon: {
                            Image(systemName: "dial.medium")
                        }
                        .font(.subheadline)
                        .foregroundStyle(Theme.bark)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .card()

                if !shared.schedule.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeader(title: shared.style.title)
                        PourScheduleSummary(schedule: shared.schedule, style: shared.style)
                    }
                    .card()
                }

                if shared.hasProfile || !(shared.fn ?? []).isEmpty {
                    VStack(alignment: .leading, spacing: 14) {
                        SectionHeader(title: "How it tasted")
                        if shared.hasProfile {
                            FlavorRadar(series: [.init(values: shared.profile.mapValues(Double.init), color: Theme.forest)])
                                .frame(height: 220)
                        }
                        if let notes = shared.fn, !notes.isEmpty {
                            FlowLayout { ForEach(notes, id: \.self) { Chip(text: $0) } }
                        }
                    }
                    .card()
                }

                if let b = shared.b {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeader(title: "Beans")
                        InfoGrid(items: [
                            ("Roaster", b.r ?? ""), ("Origin", b.o ?? ""), ("Region", b.rg ?? ""),
                            ("Producer", b.pr ?? ""), ("Varietal", b.va ?? ""), ("Process", b.p ?? ""),
                            ("Roast", b.rl ?? ""), ("Altitude", b.al ?? ""),
                        ])
                        if let notes = b.tn, !notes.isEmpty {
                            FlowLayout { ForEach(notes, id: \.self) { Chip(text: $0) } }
                        }
                        if libraryBean != nil {
                            Label(addedBean == nil ? "Already in your library" : "Added to your library",
                                  systemImage: "checkmark.circle.fill")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(Theme.moss)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card()
                }

                VStack(spacing: 12) {
                    Button(action: startBrew) {
                        Label("Brew this", systemImage: "cup.and.saucer")
                    }
                    .buttonStyle(PrimaryButtonStyle())

                    if hasBean, libraryBean == nil {
                        Button { addBean() } label: {
                            Label("Add beans to library", systemImage: "leaf")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                        }
                        .foregroundStyle(Theme.forest)
                    }
                }

                Text("Shared as a link. Nothing was uploaded, and nothing is saved until you choose.")
                    .font(.caption)
                    .foregroundStyle(Theme.bark)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
            }
            .padding()
        }
        .confirmationDialog("Add \(shared.beanName) to your library too?",
                            isPresented: $askingToAddBean, titleVisibility: .visible) {
            Button("Add beans and brew") { openForm(with: addBean()) }
            Button("Brew without adding") { openForm(with: nil) }
        } message: {
            Text("Your brew will be linked to these beans, so it shows up in their history and on Palate.")
        }
        .sheet(item: $brewRequest, onDismiss: {
            // Saved a brew from it: the preview has done its job.
            if brews.count > brewCountBeforeForm { close() }
        }) { request in
            BrewFormView(brew: nil, preselectedBean: request.bean, shared: shared)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(shared.method.nonEmpty.map { "A shared \($0)" } ?? "A shared brew")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.moss)
            if hasBean {
                Text(shared.beanName).font(Theme.title(26)).foregroundStyle(Theme.forestDark)
                if !shared.beanSubtitle.isEmpty {
                    Text(shared.beanSubtitle).font(.subheadline).foregroundStyle(Theme.bark)
                }
            } else {
                Text(shared.method.nonEmpty ?? "Brew").font(Theme.title(26)).foregroundStyle(Theme.forestDark)
            }
            if let r = shared.r, r > 0 {
                HStack(spacing: 6) {
                    StarsDisplay(rating: r, size: 14, showsValue: true)
                    Text("their rating").font(.caption).foregroundStyle(Theme.bark)
                }
                .padding(.top, 2)
            }
        }
    }

    private func startBrew() {
        if hasBean, libraryBean == nil {
            askingToAddBean = true
        } else {
            openForm(with: libraryBean)
        }
    }

    private func openForm(with bean: Bean?) {
        brewCountBeforeForm = brews.count
        brewRequest = BrewRequest(bean: bean)
    }

    @discardableResult
    private func addBean() -> Bean {
        if let libraryBean { return libraryBean }
        let bean = shared.makeBean()
        context.insert(bean)
        withAnimation { addedBean = bean }
        return bean
    }
}

private struct BrewRequest: Identifiable {
    let id = UUID()
    let bean: Bean?
}

private struct SharedBrewError: View {
    let error: SharedBrew.LinkError

    var body: some View {
        VStack(spacing: 16) {
            switch error {
            case .newerVersion:
                EmptyStateView(symbol: "arrow.down.app",
                               title: "Update Brew Journal",
                               message: "This brew was shared from a newer version of Brew Journal. Update the app to open it.")
                if let url = AppConfig.appStoreID.flatMap({ URL(string: "https://apps.apple.com/app/id\($0)") }) {
                    Link("Open the App Store", destination: url)
                        .buttonStyle(PrimaryButtonStyle())
                        .padding(.horizontal, 40)
                }
            case .notABrewLink, .unreadable:
                EmptyStateView(symbol: "link.badge.plus",
                               title: "Couldn't open this link",
                               message: "The link looks incomplete. Ask whoever sent it to share it again.")
            }
            Spacer()
        }
        .padding(.top, 40)
    }
}
