import StoreKit
import SwiftUI

/// Picks up exactly where the system launch screen (dark green + logo) leaves off,
/// brings in the app name, then fades into the app.
struct SplashView: View {
    @State private var showName = false

    var body: some View {
        ZStack {
            Theme.forest.ignoresSafeArea()
            Image("Logo")
                .resizable()
                .frame(width: 180, height: 180)   // same size and spot as the launch screen image
                .overlay(alignment: .bottom) {
                    VStack(spacing: 6) {
                        Text("Brew Journal")
                            .font(.system(size: 36, weight: .semibold, design: .serif))
                        Text("Beans · Brews · Palate")
                            .font(.footnote.weight(.medium))
                            .tracking(1.5)
                            .opacity(0.7)
                    }
                    .foregroundStyle(Theme.cream)
                    .fixedSize()
                    .offset(y: showName ? 90 : 104)
                    .opacity(showName ? 1 : 0)
                }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Brew Journal")
        .onAppear {
            withAnimation(.easeOut(duration: 0.6).delay(0.15)) { showName = true }
        }
    }
}

/// Shows the splash briefly on launch, then reveals the app underneath.
struct LaunchContainer<Content: View>: View {
    @ViewBuilder var content: Content
    @State private var splashVisible = true
    @State private var showRatingPrompt = false
    @State private var userLovesIt = false
    @Environment(\.openURL) private var openURL
    @Environment(\.requestReview) private var requestReview

    var body: some View {
        ZStack {
            content
            if splashVisible {
                SplashView()
                    .transition(.opacity.combined(with: .scale(scale: 1.04)))
                    .zIndex(1)
            }
        }
        .sheet(isPresented: $showRatingPrompt, onDismiss: goRate) {
            RatingPromptView { userLovesIt = true }
        }
        .task {
            LaunchTracker.recordLaunch()
            try? await Task.sleep(for: .seconds(1.4))
            withAnimation(.easeInOut(duration: 0.45)) { splashVisible = false }
            // Ask for a rating on the second open, once the app is on screen.
            if LaunchTracker.shouldShowRatingPrompt {
                try? await Task.sleep(for: .seconds(0.8))
                LaunchTracker.markRatingPromptShown()
                showRatingPrompt = true
            }
        }
    }

    /// Thumbs up: open the App Store review page, or Apple's rating pop-up until the App Store ID is set.
    private func goRate() {
        guard userLovesIt else { return }
        userLovesIt = false
        if let url = AppConfig.appStoreReviewURL {
            openURL(url)
        } else {
            Task {
                try? await Task.sleep(for: .seconds(0.4))
                requestReview()
            }
        }
    }
}

#Preview { SplashView() }
