import SwiftUI
import StoreKit
import MessageUI

/// "Enjoying Brew Journal?" — thumbs up goes to the App Store, thumbs down collects feedback for the developer.
struct RatingPromptView: View {
    /// Called when the user taps thumbs up. The presenter opens the App Store / rating pop-up
    /// after this sheet has closed (iOS ignores the rating pop-up while a sheet is animating away).
    var onLoveIt: () -> Void = {}

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    @State private var step: Step = .ask
    @State private var feedback = ""
    @State private var showMailComposer = false
    @State private var showNoMailAlert = false
    @FocusState private var feedbackFocused: Bool

    enum Step { case ask, feedback, thanks }

    var body: some View {
        VStack(spacing: 20) {
            switch step {
            case .ask: askView
            case .feedback: feedbackView
            case .thanks: thanksView
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Theme.cream.ignoresSafeArea())
        .presentationDetents(step == .feedback ? [.large] : [.height(360)])
        .presentationCornerRadius(28)
        .animation(.snappy, value: step)
        .sheet(isPresented: $showMailComposer) {
            MailComposer(to: AppConfig.developerEmail, subject: Self.subject, body: emailBody) { sent in
                if sent { step = .thanks }
            }
            .ignoresSafeArea()
        }
        .alert("Couldn't open Mail", isPresented: $showNoMailAlert) {
            Button("Copy feedback") {
                UIPasteboard.general.string = "To: \(AppConfig.developerEmail)\n\n\(emailBody)"
                step = .thanks
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Copy your feedback and email it to \(AppConfig.developerEmail).")
        }
    }

    // MARK: Steps

    private var askView: some View {
        VStack(spacing: 20) {
            Image("Logo")
                .resizable()
                .frame(width: 56, height: 56)
                .padding(14)
                .background(Theme.forest, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            VStack(spacing: 6) {
                Text("Enjoying Brew Journal?")
                    .font(Theme.title(24))
                    .foregroundStyle(Theme.forestDark)
                Text("Your answer helps shape what comes next.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.bark)
            }
            HStack(spacing: 16) {
                thumbButton(symbol: "hand.thumbsdown", label: "Not really", filled: false) {
                    step = .feedback
                }
                thumbButton(symbol: "hand.thumbsup.fill", label: "Love it", filled: true, action: rate)
            }
            Button("Not now") { dismiss() }
                .font(.subheadline)
                .foregroundStyle(Theme.bark)
        }
    }

    private var feedbackView: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Sorry to hear that")
                .font(Theme.title(24))
                .foregroundStyle(Theme.forestDark)
            Text("What would make Brew Journal better for you? This goes straight to the developer.")
                .font(.subheadline)
                .foregroundStyle(Theme.bark)
            TextField("Tell us what's missing or not working…", text: $feedback, axis: .vertical)
                .lineLimit(5...10)
                .focused($feedbackFocused)
                .padding(14)
                .background(Theme.creamLight, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.creamDeep))
            Button(action: send) {
                Label("Send to developer", systemImage: "paperplane")
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(feedback.trimmed.isEmpty)
            .opacity(feedback.trimmed.isEmpty ? 0.5 : 1)
            Button("Cancel") { dismiss() }
                .font(.subheadline)
                .foregroundStyle(Theme.bark)
                .frame(maxWidth: .infinity)
        }
        .onAppear { feedbackFocused = true }
    }

    private var thanksView: some View {
        VStack(spacing: 14) {
            Image(systemName: "heart.fill")
                .font(.system(size: 40))
                .foregroundStyle(Theme.moss)
                .padding(.top, 30)
            Text("Thank you")
                .font(Theme.title(24))
                .foregroundStyle(Theme.forestDark)
            Text("We read every note.")
                .font(.subheadline)
                .foregroundStyle(Theme.bark)
            Button("Done") { dismiss() }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.top, 10)
        }
    }

    private func thumbButton(symbol: String, label: String, filled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: symbol).font(.system(size: 30))
                Text(label).font(.subheadline.weight(.medium))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .foregroundStyle(filled ? Theme.creamLight : Theme.forest)
            .background(filled ? Theme.forest : Theme.creamLight,
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(filled ? Color.clear : Theme.creamDeep))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    // MARK: Actions

    private func rate() {
        onLoveIt()
        dismiss()
    }

    private func send() {
        if MFMailComposeViewController.canSendMail() {
            showMailComposer = true
            return
        }
        // Fall back to whatever mail app is installed.
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = AppConfig.developerEmail
        components.queryItems = [URLQueryItem(name: "subject", value: Self.subject),
                                 URLQueryItem(name: "body", value: emailBody)]
        guard let url = components.url else { showNoMailAlert = true; return }
        openURL(url) { accepted in
            if accepted { step = .thanks } else { showNoMailAlert = true }
        }
    }

    private static let subject = "Brew Journal feedback"

    private var emailBody: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return """
        \(feedback.trimmed)

        —
        Brew Journal \(version) (\(build)) · iOS \(UIDevice.current.systemVersion)
        """
    }
}

/// Wraps Apple's mail sheet so feedback can be sent without leaving the app.
struct MailComposer: UIViewControllerRepresentable {
    let to: String
    let subject: String
    let body: String
    var onFinish: (Bool) -> Void

    func makeUIViewController(context: Context) -> MFMailComposeViewController {
        let vc = MFMailComposeViewController()
        vc.mailComposeDelegate = context.coordinator
        vc.setToRecipients([to])
        vc.setSubject(subject)
        vc.setMessageBody(body, isHTML: false)
        return vc
    }

    func updateUIViewController(_ vc: MFMailComposeViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    final class Coordinator: NSObject, MFMailComposeViewControllerDelegate {
        let onFinish: (Bool) -> Void
        init(onFinish: @escaping (Bool) -> Void) { self.onFinish = onFinish }

        func mailComposeController(_ controller: MFMailComposeViewController,
                                   didFinishWith result: MFMailComposeResult, error: Error?) {
            controller.dismiss(animated: true)
            onFinish(result == .sent)
        }
    }
}
