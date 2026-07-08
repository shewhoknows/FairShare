import Foundation

/// Builds and resolves trip invite links.
///
/// Links come in two flavors that both resolve to the same trip invite code:
///  * `https://billbandit.app/join/TR-7GKX-Q2NM` — universal link, safe to
///    share anywhere. Opening it in-app requires the associated-domain
///    entitlement to be configured (see docs/BACKEND_SETUP.md).
///  * `billbandit://join/TR-7GKX-Q2NM` — custom scheme, works as soon as the
///    app is installed; used as the development-mode fallback.
public enum InviteLinkService {

    public static let webHost = "billbandit.app"
    public static let customScheme = "billbandit"

    public enum LinkError: Error, Equatable, Sendable {
        case notAnInviteLink
        case invalidCode(FriendCodeService.CodeError)

        public var userMessage: String {
            switch self {
            case .notAnInviteLink:
                return "That doesn't look like a BillBandit invite link. It should contain /join/ followed by a trip code."
            case .invalidCode(let inner):
                return inner.userMessage
            }
        }
    }

    // MARK: - Building

    public static func link(forTripInviteCode code: String) -> TripInviteLink? {
        guard FriendCodeService.isValid(code, kind: .tripInvite) else { return nil }
        guard
            let web = URL(string: "https://\(webHost)/join/\(code)"),
            let app = URL(string: "\(customScheme)://join/\(code)")
        else { return nil }
        return TripInviteLink(tripInviteCode: code, webURL: web, appURL: app)
    }

    // MARK: - Resolving

    /// Extracts a valid trip invite code from a URL (either flavor), or from
    /// pasted text that merely contains such a link or a bare code.
    public static func resolve(url: URL) -> Result<String, LinkError> {
        let pathParts = url.path.split(separator: "/").map(String.init)

        let isWeb = url.host?.lowercased() == webHost && pathParts.first?.lowercased() == "join"
        let isApp = url.scheme?.lowercased() == customScheme
            && (url.host?.lowercased() == "join" || pathParts.first?.lowercased() == "join")

        guard isWeb || isApp else { return .failure(.notAnInviteLink) }

        // Candidate code: last path component (web + app-with-path), or the
        // first path part when the scheme host was "join".
        let candidate: String?
        if url.host?.lowercased() == "join" {
            candidate = pathParts.first
        } else {
            candidate = pathParts.count >= 2 ? pathParts[1] : nil
        }
        guard let raw = candidate else { return .failure(.notAnInviteLink) }

        switch FriendCodeService.parse(raw) {
        case .success(let parsed) where parsed.kind == .tripInvite:
            return .success(parsed.code)
        case .success:
            return .failure(.invalidCode(.badPrefix))
        case .failure(let error):
            return .failure(.invalidCode(error))
        }
    }

    /// Forgiving text resolver for the "paste an invite link" flow: accepts a
    /// full link, a link buried in a message, or a bare TR- code.
    public static func resolve(pastedText: String) -> Result<String, LinkError> {
        let trimmed = pastedText.trimmingCharacters(in: .whitespacesAndNewlines)

        // 1. A URL somewhere in the text?
        for word in trimmed.split(whereSeparator: { $0.isWhitespace || $0.isNewline }) {
            if let url = URL(string: String(word)),
               url.scheme != nil,
               case .success(let code) = resolve(url: url) {
                return .success(code)
            }
        }

        // 2. A bare trip code?
        if case .success(let parsed) = FriendCodeService.parse(trimmed), parsed.kind == .tripInvite {
            return .success(parsed.code)
        }

        return .failure(.notAnInviteLink)
    }
}
