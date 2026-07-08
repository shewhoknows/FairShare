import SwiftUI

/// Add people to a trip: search saved friends, invite someone new, or (as a
/// clearly-labeled fallback) add a guest by name. Works on a binding so it
/// serves both trip creation and editing an existing trip.
struct AddParticipantsView: View {
    @Binding var participants: [TripParticipant]
    /// Participants referenced by expenses: removing them marks them
    /// "removed" instead of deleting, so past expenses keep computing.
    var lockedParticipantIDs: Set<String> = []

    @Environment(AppEnvironment.self) private var appEnvironment
    @Environment(\.dismiss) private var dismiss

    @State private var friendsState: LoadState<[Friend]> = .idle
    @State private var searchText = ""
    @State private var guestName = ""
    @State private var showingInvite = false

    var body: some View {
        NavigationStack {
            ZStack {
                BBColor.cobalt.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: BBLayout.spacingM) {
                        onTripSection
                        friendsSection
                        guestSection
                    }
                    .padding()
                }
            }
            .navigationTitle("People")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbarBackground(BBColor.cobaltDeep, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.tint(BBColor.onCobalt)
                }
            }
            .sheet(isPresented: $showingInvite) {
                AddFriendView(initialTab: .invite) { newFriend in
                    addFriend(newFriend)
                }
            }
            .task { await loadFriends() }
        }
    }

    // MARK: - Sections

    var onTripSection: some View {
        ReceiptFormSection("On this trip") {
            VStack(alignment: .leading, spacing: BBLayout.spacingS) {
                if participants.filter(\.isCountable).isEmpty {
                    Text("Nobody yet. Add friends below.")
                        .font(BBFont.handwrittenSmall)
                        .foregroundStyle(BBColor.inkFaded)
                }
                ForEach(participants.filter(\.isCountable)) { participant in
                    HStack {
                        InitialsAvatar(initials: participant.initials, size: 30)
                        Text(participant.displayName)
                            .font(BBFont.body)
                            .foregroundStyle(BBColor.ink)
                        MembershipBadge(participant: participant)
                        Spacer()
                        if participant.kind != .currentUser {
                            Button {
                                remove(participant)
                            } label: {
                                Image(systemName: "minus.circle")
                                    .foregroundStyle(BBColor.stampRed)
                            }
                            .accessibilityLabel(Text("Remove \(participant.displayName)"))
                        }
                    }
                }
                if participants.contains(where: { $0.membership == .removed }) {
                    Text("Removed people stay on old expenses so history still adds up.")
                        .font(BBFont.caption)
                        .foregroundStyle(BBColor.inkFaded)
                }
            }
        }
    }

    var friendsSection: some View {
        ReceiptFormSection("Add from friends") {
            VStack(alignment: .leading, spacing: BBLayout.spacingS) {
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(BBColor.inkFaded)
                    TextField("Search friends", text: $searchText)
                        .font(BBFont.handwritten)
                        .foregroundStyle(BBColor.inkBlue)
                        .tint(BBColor.cobalt)
                        .autocorrectionDisabled()
                }
                .padding(.bottom, 4)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(BBColor.paperLine).frame(height: 1)
                }

                switch friendsState {
                case .idle, .loading:
                    ProgressView().tint(BBColor.cobalt)
                case .failed(let message):
                    Text(message)
                        .font(BBFont.caption)
                        .foregroundStyle(BBColor.stampRed)
                case .loaded(let friends):
                    let candidates = filteredCandidates(friends)
                    if candidates.isEmpty {
                        Text(searchText.isEmpty ? "All your friends are already on the trip." : "No friends match \"\(searchText)\".")
                            .font(BBFont.caption)
                            .foregroundStyle(BBColor.inkFaded)
                    }
                    ForEach(candidates) { friend in
                        Button {
                            addFriend(friend)
                        } label: {
                            HStack {
                                FriendRow(friend: friend)
                                Image(systemName: "plus.circle.fill")
                                    .foregroundStyle(BBColor.cobalt)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }

                Button {
                    showingInvite = true
                } label: {
                    Label("Invite someone new", systemImage: "paperplane")
                }
                .buttonStyle(.bbSecondary)
            }
        }
    }

    var guestSection: some View {
        ReceiptFormSection("Or add a guest") {
            VStack(alignment: .leading, spacing: BBLayout.spacingS) {
                Text("Guests are name-only placeholders — they can't see the trip until invited.")
                    .font(BBFont.caption)
                    .foregroundStyle(BBColor.inkFaded)
                HandwrittenTextField("Guest name", placeholder: "Tempo Driver Anna", text: $guestName)
                Button {
                    addGuest()
                } label: {
                    Label("Add guest", systemImage: "person.fill.questionmark")
                }
                .buttonStyle(.bbSecondary)
                .disabled(guestName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    // MARK: - Actions

    func loadFriends() async {
        friendsState = .loading
        do {
            let friends = try await appEnvironment.services.friends.friends()
            friendsState = .loaded(friends)
        } catch let error as BackendError {
            friendsState = .failed(error.userMessage)
        } catch {
            friendsState = .failed("Couldn't load your friends.")
        }
    }

    func filteredCandidates(_ friends: [Friend]) -> [Friend] {
        let onTrip = Set(participants.filter(\.isCountable).compactMap(\.friendID))
        let query = searchText.trimmingCharacters(in: .whitespaces)
        return friends.filter { friend in
            friend.status != .inactive
                && !onTrip.contains(friend.id)
                && (query.isEmpty || friend.displayName.localizedCaseInsensitiveContains(query))
        }
    }

    func addFriend(_ friend: Friend) {
        // Re-adding someone who was removed restores them instead of duplicating.
        if let index = participants.firstIndex(where: { $0.friendID == friend.id }) {
            participants[index].membership = friend.status == .invitedPending ? .pending : .joined
            return
        }
        participants.append(.from(friend: friend))
    }

    func addGuest() {
        let trimmed = guestName.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        participants.append(.guest(named: trimmed))
        guestName = ""
    }

    func remove(_ participant: TripParticipant) {
        guard let index = participants.firstIndex(where: { $0.id == participant.id }) else { return }
        if lockedParticipantIDs.contains(participant.id) {
            participants[index].membership = .removed
        } else {
            participants.remove(at: index)
        }
    }
}

#Preview {
    struct Demo: View {
        @State var participants: [TripParticipant] = SeedData.make().trips[0].participants
        var body: some View {
            AddParticipantsView(participants: $participants, lockedParticipantIDs: ["p-priya"])
                .environment(AppEnvironment.preview())
        }
    }
    return Demo()
}
