import SwiftUI

/// A short celebration shown after saving something new: the hero pops in, a burst of beans flies out,
/// and (for brews) the rating fills in. Dismisses itself after a moment, or on tap.
struct SaveCelebration: View {
    enum Hero {
        case cup               // a steaming cup, for brews
        case beans(Data?)      // the bean photo if there is one, otherwise a big bean
    }

    let hero: Hero
    let headline: String
    let detail: String
    let subline: String
    var stars: Double = 0     // 0 = no stars row
    let onFinish: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var heroIn = false
    @State private var burst = false
    @State private var fadeBeans = false
    @State private var textIn = false
    @State private var shownStars = 0.0
    @State private var finished = false

    var body: some View {
        ZStack {
            Theme.forest.ignoresSafeArea()

            VStack(spacing: 22) {
                ZStack {
                    if !reduceMotion {
                        ForEach(0..<12, id: \.self) { i in bean(i) }
                    }
                    heroView
                        .scaleEffect(heroIn ? 1 : 0.3)
                        .rotationEffect(.degrees(heroIn || reduceMotion ? 0 : -25))
                        .opacity(heroIn ? 1 : 0)
                }
                .frame(height: 170)

                VStack(spacing: 8) {
                    Text(headline)
                        .font(Theme.title(30))
                        .foregroundStyle(Theme.cream)
                    if !detail.isEmpty {
                        Text(detail)
                            .font(.subheadline)
                            .foregroundStyle(Theme.sage)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                    }
                    if stars > 0 {
                        StarsDisplay(rating: shownStars, size: 22, emptyColor: Theme.cream.opacity(0.3))
                            .padding(.top, 6)
                    }
                    Text(subline)
                        .font(.footnote)
                        .foregroundStyle(Theme.cream.opacity(0.7))
                        .padding(.top, 4)
                }
                .padding(.horizontal, 32)
                .opacity(textIn ? 1 : 0)
                .offset(y: textIn ? 0 : 14)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: finish)
        .sensoryFeedback(.success, trigger: heroIn)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Double-tap to close")
        .task { await play() }
    }

    @ViewBuilder
    private var heroView: some View {
        switch hero {
        case .cup:
            ZStack {
                if !reduceMotion {
                    HStack(spacing: 10) {
                        ForEach(0..<3, id: \.self) { i in SteamWisp(delay: Double(i) * 0.3) }
                    }
                    .offset(x: -6, y: -62)
                }
                Image(systemName: "cup.and.saucer.fill")
                    .font(.system(size: 72))
                    .foregroundStyle(Theme.cream)
            }
        case .beans(let data):
            if let data, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 120, height: 120)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Theme.cream, lineWidth: 4))
                    .shadow(color: .black.opacity(0.25), radius: 10, y: 4)
            } else {
                Image("Logo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 110)
            }
        }
    }

    /// One of the small beans that fly out from the middle.
    private func bean(_ i: Int) -> some View {
        let angle = Double(i) / 12 * 2 * .pi + (i.isMultiple(of: 2) ? 0.15 : -0.1)
        let distance: CGFloat = i.isMultiple(of: 3) ? 120 : 95
        return Image("Logo")
            .resizable()
            .scaledToFit()
            .frame(width: i.isMultiple(of: 2) ? 18 : 13)
            .rotationEffect(.degrees(burst ? Double(i * 47) : 0))
            .offset(x: burst ? cos(angle) * distance : 0, y: burst ? sin(angle) * distance : 0)
            .opacity(burst && !fadeBeans ? 0.9 : 0)
            .scaleEffect(burst ? 1 : 0.2)
    }

    private func play() async {
        withAnimation(.spring(response: 0.45, dampingFraction: 0.55)) { heroIn = true }
        if !reduceMotion {
            withAnimation(.easeOut(duration: 0.9).delay(0.1)) { burst = true }
            withAnimation(.easeIn(duration: 0.5).delay(0.75)) { fadeBeans = true }
        }
        withAnimation(.easeOut(duration: 0.4).delay(0.25)) { textIn = true }
        withAnimation(.easeOut(duration: 0.8).delay(0.55)) { shownStars = stars }

        try? await Task.sleep(for: .seconds(2.4))
        finish()
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        onFinish()
    }
}

extension SaveCelebration {
    /// After logging a new brew. The headline follows the rating.
    /// With `offersDialIn`, the subline says the dial-in helper comes next.
    static func brew(stars: Double, detail: String, offersDialIn: Bool = false,
                     onFinish: @escaping () -> Void) -> SaveCelebration {
        var (headline, subline): (String, String) = switch stars {
        case 4.5...: ("What a cup!", "One for the books.")
        case 3.5..<4.5: ("Nicely brewed", "Your palate thanks you.")
        case 2..<3.5: ("Logged and noted", "Every cup teaches you something.")
        case 0.1..<2: ("Noted for next time", "The next one will be better.")
        default: ("Brew logged", "Saved to your journal.")
        }
        if offersDialIn { subline = "Let's work out what to change next time." }
        return SaveCelebration(hero: .cup, headline: headline, detail: detail, subline: subline,
                               stars: stars, onFinish: onFinish)
    }

    /// After adding new beans to the library.
    static func beans(photo: Data?, detail: String, onFinish: @escaping () -> Void) -> SaveCelebration {
        SaveCelebration(hero: .beans(photo), headline: "Fresh beans!", detail: detail,
                        subline: "Ready for their first brew.", onFinish: onFinish)
    }
}

/// A wavy line of steam that rises and fades, over and over.
private struct SteamWisp: View {
    let delay: Double
    @State private var rising = false

    var body: some View {
        WaveLine()
            .stroke(Theme.cream.opacity(0.75), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            .frame(width: 10, height: 30)
            .offset(y: rising ? -22 : 6)
            .opacity(rising ? 0 : 0.9)
            .onAppear {
                withAnimation(.easeOut(duration: 1.3).repeatForever(autoreverses: false).delay(delay)) {
                    rising = true
                }
            }
    }
}

private struct WaveLine: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.addCurve(to: CGPoint(x: rect.midX, y: rect.minY),
                   control1: CGPoint(x: rect.minX - rect.width * 0.4, y: rect.maxY - rect.height * 0.35),
                   control2: CGPoint(x: rect.maxX + rect.width * 0.4, y: rect.minY + rect.height * 0.35))
        return p
    }
}
