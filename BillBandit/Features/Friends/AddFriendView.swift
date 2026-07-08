import SwiftUI

/// Add someone: search people by email, or invite a person who isn't on
/// BillBandit yet. (Adding by code has its own screens: EnterCodeView and
/// ScanCodeView.)
struct AddFriendView: View {
    enum Tab: String, CaseIterable {
        case search = "Find someone"
        case invite = "Invite someone"
    }

    var initialTab: Tab = .search
    /// When presented from a trip's people picker, the new friend is handed
    /// back so they can be dropped straight onto the trip.
    var onFriendAdded: ((Friend) -> Void)? = nil

    @Environment(AppEnvironment.self) private var appEnvironment
    @Environment(\.dismiss) private var dismiss

    @State private var tab: Tab = .search
    @State private var lookupText = ""
    @State private var lookupState: LoadState<[Friend]> = .idle
    @State private var inviteName = ""
    @State private var inviteEmail = ""
    @State private var invitePhone = ""
    @State private var saveState: SaveState = .idle
    @State private var addedFriend: Friend?

    var body: some View {
        NavigationStack {
            ZStack {
                BBColor.cobalt.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: BBLayout.spacingM) {
                        Picker("Mode", selection: $tab) {
                            ForEach(Tab.allCases, id: \.self) { tab in
                                Text(tab.rawValue).tag(tab)
                            }
                        }
                        .pickerStyle(.segmented)
                        .padding(6)
                        .background(BBColor.cream)
                        .clipShape(RoundedRectangle(cornerRadius: BBLayout.radiusChip))

                        if let friend = addedFriend {
                            successCard(friend)
                        } else {
                            switch tab {
                            case .search: searchCard
                            case .invite: inviteCard
                            }
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("Add a friend")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbarBackground(BBColor.cobaltDeep, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(addedFriend == nil ? "Cancel" : "Done") { dismiss() }
                        .tint(BBColor.onCobalt)
                }
            }
            .onAppear { tab = initialTab }
        }
    }

    // MARK: - Search by email/phone

    var searchCard: some View {
        ReceiptFormSection("Search by email or phone") {
            VStack(alignment: .leading, spacing: BBLayout.spacingM) {
                HandwrittenTextField("Email or phone", placeholder: "priya@example.com", text: $lookupText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                Button {
                    Task { await lookup() }
                } label: {
                    if lookupState.isLoading {
                        ProgressView().tint(BBColor.onCobalt)
                    } else {
                        Label("Search", systemImage: "magnifyingglass")
                    }
                }
                .buttonStyle(.bbPrimary)
                .disabled(lookupText.trimmingCharacters(in: .whitespaces).isEmpty || lookupState.isLoading)

                switch lookupState {
                case .idle, .loading:
                    EmptyView()
                case .failed(let message):
                    Text(message)
                        .font(BBFont.caption)
                        .foregroundStyle(BBColor.stampRed)
                case .loaded(let people):
                    if people.isEmpty {
                        Text("Nobody found with that address. Invite them instead — the tab up top.")
                            .font(BBFont.caption)
                            .foregroundStyle(BBColor.inkFaded)
                    } else {
                        ForEach(people) { person in
                            Button {
                                Task { await addByCode(person) }
                            } label: {
                                HStack {
                                    FriendRow(friend: person)
                                    Image(systemName: "plus.circle.fill")
                                        .foregroundStyle(BBColor.cobalt)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Text("People are only findable by the exact email on their profile — no browsing, no fuzzy matching, no surprises.")
                    .font(BBFont.caption)
                    .foregroundStyle(BBColor.inkFaded)
            }
        }
    }

    // MARK: - Invite

    var inviteCard: some View {
        ReceiptFormSection("Invite someone new") {
            VStack(alignment: .leading, spacing: BBLayout.spacingM) {
                HandwrittenTextField("Name", placeholder: "Nikhil Rao", text: $inviteName)
                HandwrittenTextField("Email (optional)", placeholder: "nikhil@example.com", text: $inviteEmail)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.emailAddress)
                HandwrittenTextField("Phone (optional)", placeholder: "+91 …", text: $invitePhone)
                    .keyboardType(.phonePad)

                if let message = saveState.errorMessage {
                    Text(message)
                        .font(BBFont.caption)
                        .foregroundStyle(BBColor.stampRed)
                }

                Button {
                    Task { await sendInvite() }
                } label: {
                    if saveState.isSaving {
                        ProgressView().tint(BBColor.onCobalt)
                    } else {
                        Label("Add as invited", systemImage: "paperplane")
                    }
                }
                .buttonStyle(.bbPrimary)
                .disabled(inviteName.trimmingCharacters(in: .whitespaces).isEmpty || saveState.isSaving)

                Text("They'll show as invited until they join BillBandit. You can put them on trips and expenses right away.")
                    .font(BBFont.caption)
                    .foregroundStyle(BBColor.inkFaded)
            }
        }
    }

    func successCard(_ friend: Friend) -> some View {
        ReceiptCard {
            VStack(spacing: BBLayout.spacingM) {
                StampBadge(friend.status == .invitedPending ? "invited" : "added", tone: .green)
                    .scaleEffect(1.3)
                FriendRow(friend: friend)
                Button("Done") { dismiss() }
                    .buttonStyle(.bbPrimary)
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Actions

    func lookup() async {
        lookupState = .loading
        do {
            let people = try await appEnvironment.services.friends.lookupPerson(emailOrPhone: lookupText)
            lookupState = .loaded(people)
        } catch let error as BackendError {
            lookupState = .failed(error.userMessage)
        } catch {
            lookupState = .failed("Search didn't go through. Try again.")
        }
    }

    func addByCode(_ person: Friend) async {
        guard let code = person.friendCode else { return }
        saveState = .saving
        do {
            let friend = try await appEnvironment.services.friends.addFriend(byCode: code)
            saveState = .saved
            addedFriend = friend
            onFriendAdded?(friend)
        } catch let error as BackendError {
            saveState = .failed(error.userMessage)
            lookupState = .failed(error.userMessage)
        } catch {
            saveState = .failed("Couldn't add them. Try again.")
        }
    }

    func sendInvite() async {
        saveState = .saving
        do {
            let friend = try await appEnvironment.services.friends.invite(
                name: inviteName,
                email: inviteEmail.trimmingCharacters(in: .whitespaces).isEmpty ? nil : inviteEmail.trimmingCharacters(in: .whitespaces),
                phone: invitePhone.trimmingCharacters(in: .whitespaces).isEmpty ? nil : invitePhone.trimmingCharacters(in: .whitespaces)
            )
            saveState = .saved
            addedFriend = friend
            onFriendAdded?(friend)
        } catch let error as BackendError {
            saveState = .failed(error.userMessage)
        } catch {
            saveState = .failed("Couldn't send the invite. Try again.")
        }
    }
}

#Preview {
    AddFriendView()
        .environment(AppEnvironment.preview())
}
