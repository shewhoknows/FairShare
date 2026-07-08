import Foundation
import SwiftUI

/// Where an opened URL should take the user.
public enum DeepLink: Equatable, Sendable {
    /// Join the trip behind this invite code (from a universal link or the
    /// billbandit:// scheme).
    case joinTrip(inviteCode: String)
}

/// Parses incoming URLs and holds the pending destination until the UI is
/// ready to present it (e.g. after sign-in completes).
@MainActor
@Observable
public final class DeepLinkRouter {
    public private(set) var pending: DeepLink?

    public init() {}

    /// Returns true if the URL was recognized.
    @discardableResult
    public func handle(_ url: URL) -> Bool {
        switch InviteLinkService.resolve(url: url) {
        case .success(let code):
            pending = .joinTrip(inviteCode: code)
            return true
        case .failure:
            return false
        }
    }

    public func consumePending() -> DeepLink? {
        defer { pending = nil }
        return pending
    }

    public func clear() {
        pending = nil
    }
}
