import Foundation
import SwiftUI
import AuthenticationServices

/// Auth/session state for the whole app. Owns the current profile and the
/// Sign in with Apple ceremony; everything else just reads `phase`.
@MainActor
@Observable
public final class SessionStore {

    public enum Phase {
        case restoring
        case signedOut
        case signedIn(UserProfile)
    }

    public private(set) var phase: Phase = .restoring
    public private(set) var lastError: String?

    let auth: AuthRepository
    let environment: AppEnvironment

    public init(environment: AppEnvironment) {
        self.environment = environment
        self.auth = environment.services.auth
    }

    public var currentProfile: UserProfile? {
        if case .signedIn(let profile) = phase { return profile }
        return nil
    }

    // MARK: - Session lifecycle

    public func restore() async {
        phase = .restoring
        do {
            if let profile = try await auth.restoreSession() {
                phase = .signedIn(profile)
            } else {
                phase = .signedOut
            }
        } catch {
            phase = .signedOut
        }
    }

    /// Handles the result of SwiftUI's `SignInWithAppleButton`.
    public func completeSignInWithApple(_ result: Result<ASAuthorization, Error>) async {
        switch result {
        case .failure(let error):
            if let authError = error as? ASAuthorizationError, authError.code == .canceled {
                return // user changed their mind; not an error worth showing
            }
            lastError = "Sign in didn't go through. \(error.localizedDescription)"

        case .success(let authorization):
            guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential else {
                lastError = "Sign in didn't return an Apple ID. Try again."
                return
            }
            let name = [credential.fullName?.givenName, credential.fullName?.familyName]
                .compactMap { $0 }
                .joined(separator: " ")
            do {
                let result = try await auth.signIn(
                    appleUserID: credential.user,
                    fullName: name.isEmpty ? nil : name,
                    email: credential.email
                )
                lastError = nil
                phase = .signedIn(result.profile)
            } catch let error as BackendError {
                lastError = error.userMessage
            } catch {
                lastError = "Sign in didn't go through. \(error.localizedDescription)"
            }
        }
    }

    /// Development mode only: sign in as the seeded local user.
    public func signInAsDevelopmentUser() async {
        guard let backend = environment.mockBackend else { return }
        do {
            let profile = try await backend.signInAsSeededUser()
            lastError = nil
            phase = .signedIn(profile)
        } catch {
            lastError = "Couldn't start the development session."
        }
    }

    public func updateDisplayName(_ name: String) async {
        do {
            let profile = try await auth.updateDisplayName(name)
            phase = .signedIn(profile)
            lastError = nil
        } catch let error as BackendError {
            lastError = error.userMessage
        } catch {
            lastError = "Couldn't save your name. Try again."
        }
    }

    public func signOut() async {
        try? await auth.signOut()
        phase = .signedOut
    }

    public func clearError() {
        lastError = nil
    }
}
