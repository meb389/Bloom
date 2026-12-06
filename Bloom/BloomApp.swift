import SwiftUI
import SwiftData

@main
struct BloomApp: App {
    init() {
        // Serif, forest-green navigation titles throughout the app.
        let forest = UIColor(red: 0x14/255, green: 0x28/255, blue: 0x1C/255, alpha: 1)
        let large = UIFont.systemFont(ofSize: 34, weight: .semibold)
        let inline = UIFont.systemFont(ofSize: 17, weight: .semibold)
        func serif(_ f: UIFont) -> UIFont {
            f.fontDescriptor.withDesign(.serif).map { UIFont(descriptor: $0, size: f.pointSize) } ?? f
        }
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        appearance.largeTitleTextAttributes = [.foregroundColor: forest, .font: serif(large)]
        appearance.titleTextAttributes = [.foregroundColor: forest, .font: serif(inline)]
        let nav = UINavigationBar.appearance()
        nav.standardAppearance = appearance
        nav.scrollEdgeAppearance = appearance
        nav.compactAppearance = appearance

        TipJar.shared.startListening()
    }

    var body: some Scene {
        WindowGroup {
            LaunchContainer { RootView() }
                .tint(Theme.forest)
                .preferredColorScheme(.light)
                #if DEBUG
                .modifier(SampleDataSeeder())
                #endif
        }
        .modelContainer(for: [Bean.self, Brew.self, Recipe.self])
    }
}

struct RootView: View {
    @State private var incomingShare: IncomingShare?

    var body: some View {
        TabView {
            Tab("Brews", systemImage: "cup.and.saucer") { BrewListView() }
            Tab("Beans", systemImage: "leaf") { BeanLibraryView() }
            Tab("Palate", systemImage: "chart.bar.xaxis") { PalateView() }
        }
        // Shared brew links: https://www.brewjournalapp.com/r#… (Universal Link) or brewjournal://r#…
        .onOpenURL { url in
            guard SharedBrew.isBrewLink(url) else { return }
            incomingShare = IncomingShare(result: SharedBrew.decode(url))
        }
        .sheet(item: $incomingShare) { SharedBrewView(incoming: $0) }
    }
}
