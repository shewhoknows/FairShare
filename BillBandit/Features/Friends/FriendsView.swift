import SwiftUI

/// The friends tab: your code card, your people, and doors to every way of
/// adding someone — search, invite, enter a code, scan a code.
struct FriendsView: View {
    @Environment(AppEnvironment.self) private var appEnvironment
    @Environment(SessionStore.self) private var session

    @State private var model: FriendsViewModel?
    @State private var showingAdd = false
    @State private var showingMyCode = false
    @State private var showingEnterCode = false
    @State private var showingScan = false

    var body: some View {
        NavigationStack {
            ZStack {
                BBColor.cobalt.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: BBLayout.spacingM) {
                        if let profile = session.currentProfile {
                            FriendCodeCard(profile: profile) {
                                showingMyCode = true
                            }
                        }

                        actionRow

                        friendsList
                    }
                    .padding()
                }
                .refreshable { await model?.load() }
            }
            .navigationTitle("Friends")
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbarBackground(BBColor.cobaltDeep, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAdd = true
                    } label: {
                        Label("Add friend", systemImage: "person.badge.plus")
                    }
                    .tint(BBColor.onCobalt)
                }
            }
            .sheet(isPresented: $showingAdd, onDismiss: reload) {
                AddFriendView(initialTab: .search, onFriendAdded: nil)
            }
            .sheet(isPresented: $showingMyCode) {
                MyCodeView()
            }
            .sheet(isPresented: $showingEnterCode, onDismiss: reload) {
                EnterCodeView()
            }
            .sheet(isPresented: $showingScan, onDismiss: reload) {
                ScanCodeView()
            }
        }
        .task {
            if model == nil {
                model = FriendsViewModel(repository: appEnvironment.services.friends)
            }
            await model?.load()
        }
    }

    func reload() {
        Task { await model?.load() }
    }

    var actionRow: some View {
        HStack(spacing: BBLayout.spacingS) {
            quickAction(icon: "keyboard", label: "Enter code") { showingEnterCode = true }
            quickAction(icon: "qrcode.viewfinder", label: "Scan code") { showingScan = true }
            quickAction(icon: "qrcode", label: "My code") { showingMyCode = true }
        }
    }

    func quickAction(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.title3)
                Text(label)
                    .font(BBFont.caption)
            }
            .foregroundStyle(BBColor.onCobalt)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: BBLayout.radiusChip)
                    .fill(BBColor.cobaltDeep.opacity(0.7))
            )
        }
    }

    @ViewBuilder
    var friendsList: some View {
        if let model {
            @Bindable var model = model
            ReceiptCard {
                VStack(alignment: .leading, spacing: BBLayout.spacingS) {
                    Text("Your people").receiptLabelStyle()
                    Rectangle().fill(BBColor.paperLine).frame(height: 1)

                    switch model.state {
                    case .idle, .loading:
                        ProgressView().tint(BBColor.cobalt)
                            .frame(maxWidth: .infinity)
                    case .failed(let message):
                        BBEmptyState(title: "Couldn't load friends", message: message, actionTitle: "Try again", action: reload)
                    case .loaded(let friends):
                        if friends.isEmpty {
                            BBEmptyState(
                                title: "No friends yet",
                                message: "Share your code or invite someone — splitting alone is just a diary.",
                                actionTitle: "Add a friend",
                                action: { showingAdd = true }
                            )
                        } else {
                            HStack {
                                Image(systemName: "magnifyingglass")
                                    .foregroundStyle(BBColor.inkFaded)
                                TextField("Search friends", text: $model.searchText)
                                    .font(BBFont.handwritten)
                                    .foregroundStyle(BBColor.inkBlue)
                                    .tint(BBColor.cobalt)
                                    .autocorrectionDisabled()
                            }
                            .padding(.bottom, 4)
                            .overlay(alignment: .bottom) {
                                Rectangle().fill(BBColor.paperLine).frame(height: 1)
                            }

                            ForEach(model.visibleFriends.filter { $0.status != .inactive }) { friend in
                                FriendRow(friend: friend)
                                    .contextMenu {
                                        Button(role: .destructive) {
                                            Task { await model.remove(friend) }
                                        } label: {
                                            Label("Remove friend", systemImage: "person.badge.minus")
                                        }
                                    }
                            }
                        }
                    }
                }
            }
        }
    }
}

#Preview {
    let env = AppEnvironment.preview()
    let session = SessionStore(environment: env)
    return FriendsView()
        .environment(env)
        .environment(session)
        .task { await session.signInAsDevelopmentUser() }
}
