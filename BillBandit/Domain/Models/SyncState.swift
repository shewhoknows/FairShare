import Foundation

/// Errors surfaced by any backend implementation. Every case carries a
/// human-friendly message — views show `userMessage` verbatim.
public enum BackendError: Error, Equatable, Sendable {
    case notSignedIn
    case notFound(String)
    case conflict(String)
    case network(String)
    case permissionDenied(String)
    case invalidInput(String)
    case notSupported(String)

    public var userMessage: String {
        switch self {
        case .notSignedIn:
            return "You're not signed in yet. Sign in to sync your trips."
        case .notFound(let what):
            return "We couldn't find that \(what). It may have been removed."
        case .conflict(let detail):
            return "Someone else changed this at the same time. \(detail)"
        case .network(let detail):
            return "Couldn't reach the ledger in the cloud. \(detail)"
        case .permissionDenied(let detail):
            return "You don't have permission to do that. \(detail)"
        case .invalidInput(let detail):
            return detail
        case .notSupported(let detail):
            return detail
        }
    }
}

/// Generic load lifecycle for screens backed by async data.
public enum LoadState<Value: Sendable>: Sendable {
    case idle
    case loading
    case loaded(Value)
    case failed(String)

    public var value: Value? {
        if case .loaded(let value) = self { return value }
        return nil
    }

    public var isLoading: Bool {
        if case .loading = self { return true }
        return false
    }

    public var errorMessage: String? {
        if case .failed(let message) = self { return message }
        return nil
    }
}

/// Save lifecycle for forms.
public enum SaveState: Equatable, Sendable {
    case idle
    case saving
    case saved
    case failed(String)

    public var isSaving: Bool { self == .saving }

    public var errorMessage: String? {
        if case .failed(let message) = self { return message }
        return nil
    }
}
