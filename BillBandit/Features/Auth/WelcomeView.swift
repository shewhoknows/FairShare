import SwiftUI
import AuthenticationServices

/// Launch/welcome + Sign in with Apple. In development mode, a clearly
/// labeled side door skips Apple auth entirely.
struct WelcomeView: View {
    @Environment(AppEnvironment.self) private var appEnvironment
    @Environment(SessionStore.self) private var session

    var body: some View {
        ZStack {
            BBColor.cobalt.ignoresSafeArea()

            VStack(spacing: BBLayout.spacingL) {
                Spacer()

                RaccoonMascot(size: 110)

                VStack(spacing: BBLayout.spacingS) {
                    Text("BillBandit")
                        .font(BBFont.handwrittenLarge)
                        .foregroundStyle(BBColor.onCobalt)
                    Text("The trip ledger that keeps everyone honest.")
                        .font(BBFont.body)
                        .foregroundStyle(BBColor.onCobaltFaded)
                        .multilineTextAlignment(.center)
                }

                ReceiptCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("How it works")
                            .receiptLabelStyle()
                        bulletLine("Create a trip, rope in your friends")
                        bulletLine("Jot down every shared expense")
                        bulletLine("We tally who owes whom — to the paisa")
                    }
                }
                .padding(.horizontal, BBLayout.spacingL)

                Spacer()

                VStack(spacing: BBLayout.spacingM) {
                    if let error = session.lastError {
                        Text(error)
                            .font(BBFont.caption)
                            .foregroundStyle(BBColor.onCobalt)
                            .padding(10)
                            .background(BBColor.stampRed.opacity(0.85))
                            .clipShape(RoundedRectangle(cornerRadius: BBLayout.radiusChip))
                            .multilineTextAlignment(.center)
                    }

                    SignInWithAppleButton(.signIn) { request in
                        request.requestedScopes = [.fullName, .email]
                    } onCompletion: { result in
                        Task { await session.completeSignInWithApple(result) }
                    }
                    .signInWithAppleButtonStyle(.white)
                    .frame(height: 50)
                    .clipShape(RoundedRectangle(cornerRadius: BBLayout.radiusButton))

                    if appEnvironment.isDevelopment {
                        Button {
                            Task { await session.signInAsDevelopmentUser() }
                        } label: {
                            Label("Continue in development mode", systemImage: "hammer")
                        }
                        .buttonStyle(.bbSecondaryOnCobalt)
                    }
                }
                .padding(.horizontal, BBLayout.spacingL)
                .padding(.bottom, BBLayout.spacingL)
            }
        }
    }

    func bulletLine(_ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "checkmark.seal.fill")
                .font(.caption)
                .foregroundStyle(BBColor.sealGold)
            Text(text)
                .font(BBFont.body)
                .foregroundStyle(BBColor.ink)
        }
    }
}

#Preview {
    let env = AppEnvironment.preview()
    return WelcomeView()
        .environment(env)
        .environment(SessionStore(environment: env))
}
