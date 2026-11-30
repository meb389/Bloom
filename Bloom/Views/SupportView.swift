import SwiftUI
import StoreKit

/// "Support the developer" tip jar.
struct SupportView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var jar = TipJar.shared
    @State private var thanked = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                if thanked { thankYou } else { tipJar }
            }
            .bloomScreen()
            .navigationTitle("Support the developer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel("Close")
                }
            }
            .task { await jar.load() }
            .alert("Something went wrong", isPresented: .init(
                get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .presentationDetents([.large])
        .presentationCornerRadius(28)
    }

    // MARK: Tip jar

    private var tipJar: some View {
        VStack(spacing: 22) {
            VStack(spacing: 14) {
                Image(systemName: "cup.and.heat.waves.fill")
                    .font(.system(size: 34))
                    .foregroundStyle(Theme.cream)
                    .frame(width: 84, height: 84)
                    .background(Theme.forest, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                Text("Buy us a cup so we can keep building")
                    .font(Theme.title(26))
                    .foregroundStyle(Theme.forestDark)
                    .multilineTextAlignment(.center)
                Text("Brew Journal is made by a tiny team running almost entirely on coffee. If it's helped you dial in a better cup, pour one back our way — it keeps the kettle on and the updates coming.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.bark)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 8)

            VStack(spacing: 12) {
                ForEach(Tip.allCases, id: \.self) { tip in tipRow(tip) }
            }

            if jar.loadState == .unavailable {
                Label("Tipping opens once Brew Journal is on the App Store.", systemImage: "info.circle")
                    .font(.footnote)
                    .foregroundStyle(Theme.bark)
                    .multilineTextAlignment(.center)
            }

            Text("Tips are a one-time thank-you and don't unlock anything. Brew Journal stays free, with no ads and no accounts.")
                .font(.caption)
                .foregroundStyle(Theme.bark.opacity(0.8))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 8)
        }
        .padding(20)
    }

    private func tipRow(_ tip: Tip) -> some View {
        let product = jar.products[tip.rawValue]
        let busy = jar.purchasing == tip
        let enabled = product != nil && jar.purchasing == nil

        return Button {
            Task { await buy(tip) }
        } label: {
            HStack(spacing: 14) {
                Image(systemName: tip.symbol)
                    .font(.title3)
                    .foregroundStyle(Theme.moss)
                    .frame(width: 46, height: 46)
                    .background(Theme.sage.opacity(0.3), in: Circle())
                VStack(alignment: .leading, spacing: 3) {
                    Text(product?.displayName ?? tip.fallbackName)
                        .font(Theme.title(17))
                        .foregroundStyle(Theme.forestDark)
                    Text(product?.description ?? tip.fallbackBlurb)
                        .font(.caption)
                        .foregroundStyle(Theme.bark)
                }
                Spacer(minLength: 8)
                Group {
                    if busy {
                        ProgressView().tint(Theme.creamLight)
                    } else if jar.loadState == .loading {
                        ProgressView().tint(Theme.creamLight)
                    } else {
                        Text(product?.displayPrice ?? tip.fallbackPrice)
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                    }
                }
                .foregroundStyle(Theme.creamLight)
                .frame(minWidth: 64, minHeight: 34)
                .padding(.horizontal, 6)
                .background(Theme.forest.opacity(enabled ? 1 : 0.4), in: Capsule())
            }
            .card()
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel("\(product?.displayName ?? tip.fallbackName), \(product?.displayPrice ?? tip.fallbackPrice)")
    }

    // MARK: Thank you

    private var thankYou: some View {
        VStack(spacing: 16) {
            Image(systemName: "heart.fill")
                .font(.system(size: 44))
                .foregroundStyle(Theme.moss)
                .padding(.top, 40)
            Text("You're the best")
                .font(Theme.title(28))
                .foregroundStyle(Theme.forestDark)
            Text("That one's going straight into the grinder. Thank you for keeping Brew Journal brewing.")
                .font(.subheadline)
                .foregroundStyle(Theme.bark)
                .multilineTextAlignment(.center)
            Button("Back to brewing") { dismiss() }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.top, 12)
        }
        .padding(24)
    }

    private func buy(_ tip: Tip) async {
        switch await jar.purchase(tip) {
        case .thanked: withAnimation(.snappy) { thanked = true }
        case .pending: errorMessage = "Your tip is waiting for approval. Thank you!"
        case .failed: errorMessage = "The tip didn't go through. You haven't been charged."
        case .cancelled: break
        }
    }
}

// MARK: - Coffee cup button for the top-left of each tab

struct SupportButtonModifier: ViewModifier {
    @State private var showing = false

    func body(content: Content) -> some View {
        content
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showing = true } label: {
                        Image(systemName: "cup.and.heat.waves")
                    }
                    .accessibilityLabel("Support the developer")
                }
            }
            .sheet(isPresented: $showing) { SupportView() }
    }
}

extension View {
    func supportButton() -> some View { modifier(SupportButtonModifier()) }
}
