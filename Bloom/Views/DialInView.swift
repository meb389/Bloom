import SwiftUI

/// Suggests one change to try after a disappointing brew. Reads the flavor sliders, or asks one quick
/// question when they're empty. The suggestion is saved on the brew, so Log a Brew can offer it next time.
struct DialInView: View {
    let brew: Brew
    /// "Brew again now": the caller opens (or turns into) Log a Brew with the change.
    let brewAgain: (DialInChange) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var problem: DialInProblem?
    @State private var asking = false

    private var history: [Brew] { brew.bean?.brews ?? [] }
    private var advice: DialInAdvice? {
        problem.flatMap { DialIn.advice(for: brew, problem: $0, history: history) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header

                    if problem == nil || asking {
                        question
                    } else if let problem, let advice {
                        result(problem, advice)
                    } else if let problem {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(problem.diagnosis).foregroundStyle(Theme.forestDark)
                            Text("Add the dose, water and temperature to this brew for a more specific suggestion.")
                                .font(.subheadline).foregroundStyle(Theme.bark)
                            Button("It tasted different") { withAnimation { asking = true } }
                                .font(.subheadline.weight(.medium)).foregroundStyle(Theme.forest)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .card()
                    }
                }
                .padding()
            }
            .bloomScreen()
            .navigationTitle("Dial in")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { SheetBarButton(title: "Done", bold: true) { dismiss() } }
            }
            .onAppear {
                if problem == nil { problem = savedProblem ?? DialIn.diagnose(brew) }
                saveTip()
            }
            .onChange(of: problem) { saveTip() }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text([brew.bean?.displayName, brew.method.nonEmpty].compactMap { $0 }.joined(separator: " · ").nonEmpty ?? "This brew")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.moss)
            Text(problem == nil || asking ? "How did it taste?" : "Try this next time")
                .font(Theme.title(26))
                .foregroundStyle(Theme.forestDark)
            if brew.stars > 0 {
                StarsDisplay(rating: brew.stars, size: 14, showsValue: true)
            }
        }
    }

    private var question: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Pick what stood out most. One change at a time works best.")
                .font(.subheadline).foregroundStyle(Theme.bark)
            ForEach(DialInProblem.allCases) { p in
                Button {
                    withAnimation { problem = p; asking = false }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: p.symbol).frame(width: 24)
                        Text(p.label).font(.headline)
                        Spacer()
                        if problem == p { Image(systemName: "checkmark").foregroundStyle(Theme.moss) }
                    }
                    .foregroundStyle(Theme.forestDark)
                    .padding(.vertical, 14)
                    .padding(.horizontal, 16)
                    .background(Theme.creamLight, in: RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.creamDeep, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func result(_ problem: DialInProblem, _ advice: DialInAdvice) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 12) {
                Label(advice.change.instruction, systemImage: "dial.medium")
                    .font(.headline)
                    .foregroundStyle(Theme.forestDark)
                Text(advice.why)
                    .foregroundStyle(Theme.forestDark)
                Text(fromSliders ? "Based on your flavor profile: \(problem.label.lowercased())." : problem.diagnosis)
                    .font(.subheadline)
                    .foregroundStyle(Theme.bark)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()

            Button {
                brewAgain(advice.change)
            } label: {
                Label("Brew again with this change", systemImage: "arrow.clockwise")
            }
            .buttonStyle(PrimaryButtonStyle())

            Button { withAnimation { asking = true } } label: {
                Text("It tasted different")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .foregroundStyle(Theme.forest)

            Text("Saved to this brew. Next time you log these beans, Log a Brew offers this change.")
                .font(.caption)
                .foregroundStyle(Theme.bark)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
        }
    }

    /// The taste behind the tip already saved on this brew, so reopening shows that suggestion
    /// instead of asking again. Tries the sliders' diagnosis first, then each answer in turn.
    private var savedProblem: DialInProblem? {
        let tip = brew.dialInTip
        guard !tip.isEmpty else { return nil }
        let candidates = [DialIn.diagnose(brew)].compactMap { $0 } + DialInProblem.allCases
        return candidates.first { DialIn.advice(for: brew, problem: $0, history: history)?.change.raw == tip }
    }

    private var fromSliders: Bool { problem != nil && problem == DialIn.diagnose(brew) }

    /// Keeps the latest suggestion on the brew for next time.
    private func saveTip() {
        if let advice { brew.dialInTip = advice.change.raw }
    }
}
