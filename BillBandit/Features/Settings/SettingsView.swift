import SwiftUI

/// Account and app info: edit display name, see your code, backend mode,
/// sign out.
struct SettingsView: View {
    @Environment(AppEnvironment.self) private var appEnvironment
    @Environment(SessionStore.self) private var session

    @State private var editingName = ""
    @State private var isEditingName = false
    @State private var showingSignOutConfirm = false

    var body: some View {
        NavigationStack {
            ZStack {
                BBColor.cobalt.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: BBLayout.spacingM) {
                        profileCard
                        backendCard
                        aboutCard

                        Button("Sign out") {
                            showingSignOutConfirm = true
                        }
                        .buttonStyle(.bbSecondaryOnCobalt)
                    }
                    .padding()
                }
            }
            .navigationTitle("Settings")
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbarBackground(BBColor.cobaltDeep, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .confirmationDialog("Sign out of BillBandit?", isPresented: $showingSignOutConfirm, titleVisibility: .visible) {
                Button("Sign out", role: .destructive) {
                    Task { await session.signOut() }
                }
                Button("Stay", role: .cancel) {}
            }
        }
    }

    var profileCard: some View {
        ReceiptCard {
            VStack(alignment: .leading, spacing: BBLayout.spacingS) {
                Text("Your profile").receiptLabelStyle()
                Rectangle().fill(BBColor.paperLine).frame(height: 1)

                if let profile = session.currentProfile {
                    HStack(spacing: BBLayout.spacingM) {
                        InitialsAvatar(initials: profile.initials, size: 48)
                        VStack(alignment: .leading, spacing: 2) {
                            if isEditingName {
                                HandwrittenTextField("Display name", placeholder: "Your name", text: $editingName)
                            } else {
                                Text(profile.displayName)
                                    .font(BBFont.handwritten)
                                    .foregroundStyle(BBColor.inkBlue)
                                if let email = profile.email {
                                    Text(email)
                                        .font(BBFont.caption)
                                        .foregroundStyle(BBColor.inkFaded)
                                }
                            }
                        }
                        Spacer()
                    }

                    if isEditingName {
                        HStack(spacing: BBLayout.spacingS) {
                            Button("Save") {
                                Task {
                                    await session.updateDisplayName(editingName.trimmingCharacters(in: .whitespaces))
                                    isEditingName = false
                                }
                            }
                            .buttonStyle(.bbPrimary)
                            .disabled(editingName.trimmingCharacters(in: .whitespaces).isEmpty)
                            Button("Cancel") { isEditingName = false }
                                .buttonStyle(.bbSecondary)
                        }
                    } else {
                        Button {
                            editingName = profile.displayName
                            isEditingName = true
                        } label: {
                            Label("Edit name", systemImage: "pencil")
                        }
                        .buttonStyle(.bbSecondary)
                    }

                    if let error = session.lastError {
                        Text(error)
                            .font(BBFont.caption)
                            .foregroundStyle(BBColor.stampRed)
                    }

                    HStack {
                        Text("Friend code").receiptLabelStyle()
                        Spacer()
                        Text(profile.friendCode)
                            .font(BBFont.receiptLabel)
                            .foregroundStyle(BBColor.ink)
                            .textSelection(.enabled)
                    }
                    .padding(.top, 4)
                }
            }
        }
    }

    var backendCard: some View {
        ReceiptCard(showsPerforation: false) {
            VStack(alignment: .leading, spacing: BBLayout.spacingS) {
                Text("Sync").receiptLabelStyle()
                Rectangle().fill(BBColor.paperLine).frame(height: 1)
                HStack {
                    switch appEnvironment.mode {
                    case .cloudKit:
                        Image(systemName: "icloud.fill").foregroundStyle(BBColor.cobalt)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("iCloud (CloudKit)").font(BBFont.cardTitle).foregroundStyle(BBColor.ink)
                            Text("Trips and expenses sync live across everyone on the trip.")
                                .font(BBFont.caption).foregroundStyle(BBColor.inkFaded)
                        }
                    case .developmentMock:
                        Image(systemName: "hammer.fill").foregroundStyle(BBColor.sealGold)
                        VStack(alignment: .leading, spacing: 2) {
                            HStack {
                                Text("Development mode").font(BBFont.cardTitle).foregroundStyle(BBColor.ink)
                                StampBadge("dev", tone: .gold, angled: false)
                            }
                            Text("Seeded in-memory data. Nothing leaves this device. See docs/BACKEND_SETUP.md to switch on CloudKit.")
                                .font(BBFont.caption).foregroundStyle(BBColor.inkFaded)
                        }
                    }
                    Spacer()
                }
            }
        }
    }

    var aboutCard: some View {
        ReceiptCard(showsPerforation: false) {
            VStack(alignment: .leading, spacing: BBLayout.spacingS) {
                HStack {
                    RaccoonMascot(size: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("BillBandit").font(BBFont.cardTitle).foregroundStyle(BBColor.ink)
                        Text("The trip ledger that keeps everyone honest.")
                            .font(BBFont.caption).foregroundStyle(BBColor.inkFaded)
                    }
                    Spacer()
                    Text("v0.1").receiptLabelStyle()
                }
            }
        }
    }
}

#Preview {
    let env = AppEnvironment.preview()
    let session = SessionStore(environment: env)
    return SettingsView()
        .environment(env)
        .environment(session)
        .task { await session.signInAsDevelopmentUser() }
}
