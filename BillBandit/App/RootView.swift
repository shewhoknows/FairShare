import SwiftUI

/// Auth gate + main tab navigation + deep-link presentation.
struct RootView: View {
    @Environment(SessionStore.self) private var session
    @Environment(DeepLinkRouter.self) private var deepLinks

    struct JoinCode: Identifiable {
        let value: String
        var id: String { value }
    }

    @State private var joinCodeToPresent: JoinCode?

    var body: some View {
        Group {
            switch session.phase {
            case .restoring:
                launchScreen
            case .signedOut:
                WelcomeView()
            case .signedIn:
                MainTabView()
            }
        }
        .task {
            await session.restore()
        }
        .onChange(of: deepLinks.pending) { _, pending in
            presentPendingLinkIfReady(pending)
        }
        .onChange(of: isSignedIn) { _, signedIn in
            if signedIn { presentPendingLinkIfReady(deepLinks.pending) }
        }
        .sheet(item: $joinCodeToPresent) { code in
            JoinTripView(prefilledCode: code.value)
        }
    }

    var isSignedIn: Bool {
        if case .signedIn = session.phase { return true }
        return false
    }

    func presentPendingLinkIfReady(_ pending: DeepLink?) {
        guard isSignedIn, case .joinTrip(let code) = pending else { return }
        _ = deepLinks.consumePending()
        joinCodeToPresent = JoinCode(value: code)
    }

    var launchScreen: some View {
        ZStack {
            BBColor.cobalt.ignoresSafeArea()
            VStack(spacing: BBLayout.spacingM) {
                RaccoonMascot(size: 96)
                Text("BillBandit")
                    .font(BBFont.handwrittenLarge)
                    .foregroundStyle(BBColor.onCobalt)
                ProgressView()
                    .tint(BBColor.onCobalt)
            }
        }
    }
}

/// The three main destinations.
struct MainTabView: View {
    var body: some View {
        TabView {
            TripListView()
                .tabItem { Label("Trips", systemImage: "airplane.departure") }
            FriendsView()
                .tabItem { Label("Friends", systemImage: "person.2") }
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape") }
        }
        .tint(BBColor.cobalt)
    }
}

#Preview("Root — signed out") {
    let env = AppEnvironment.preview()
    return RootView()
        .environment(env)
        .environment(SessionStore(environment: env))
        .environment(DeepLinkRouter())
}
