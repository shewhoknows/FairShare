import SwiftUI

/// The user's own friend code, full-screen QR treatment for handing your
/// phone across the table.
struct MyCodeView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                BBColor.cobalt.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: BBLayout.spacingM) {
                        if let profile = session.currentProfile {
                            QRCodeCard(
                                title: "\(profile.displayName)'s friend code",
                                code: profile.friendCode,
                                encodedString: profile.friendCode,
                                shareText: TripSummaryComposer.friendCodeText(profile: profile)
                            )

                            ReceiptCard(showsPerforation: false) {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("How codes work").receiptLabelStyle()
                                    Text("Friends enter or scan this code to add you. It identifies you — it never exposes your email or trips.")
                                        .font(BBFont.caption)
                                        .foregroundStyle(BBColor.inkFaded)
                                }
                            }
                        } else {
                            ReceiptCard {
                                BBEmptyState(
                                    title: "Not signed in",
                                    message: "Sign in to get your friend code."
                                )
                            }
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("My code")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbarBackground(BBColor.cobaltDeep, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.tint(BBColor.onCobalt)
                }
            }
        }
    }
}

#Preview {
    let env = AppEnvironment.preview()
    let session = SessionStore(environment: env)
    return MyCodeView()
        .environment(env)
        .environment(session)
        .task { await session.signInAsDevelopmentUser() }
}
