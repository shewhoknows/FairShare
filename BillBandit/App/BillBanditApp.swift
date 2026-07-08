import SwiftUI

@main
@MainActor
struct BillBanditApp: App {
    @State private var appEnvironment: AppEnvironment
    @State private var session: SessionStore
    @State private var deepLinks = DeepLinkRouter()

    init() {
        let environment = AppEnvironment.detect()
        _appEnvironment = State(initialValue: environment)
        _session = State(initialValue: SessionStore(environment: environment))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(appEnvironment)
                .environment(session)
                .environment(deepLinks)
                // The receipt aesthetic is designed light-first; locking the
                // scheme keeps cream paper warm regardless of system setting.
                .preferredColorScheme(.light)
                .onOpenURL { url in
                    deepLinks.handle(url)
                }
        }
    }
}
