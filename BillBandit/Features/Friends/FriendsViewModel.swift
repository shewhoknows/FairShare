import Foundation
import SwiftUI

@MainActor
@Observable
final class FriendsViewModel {
    private let repository: FriendsRepository

    var state: LoadState<[Friend]> = .idle
    var searchText = ""
    var actionError: String?

    init(repository: FriendsRepository) {
        self.repository = repository
    }

    func load() async {
        if state.value == nil { state = .loading }
        do {
            let friends = try await repository.friends()
            state = .loaded(friends)
        } catch let error as BackendError {
            state = .failed(error.userMessage)
        } catch {
            state = .failed("Couldn't load your friends. Pull to try again.")
        }
    }

    var visibleFriends: [Friend] {
        let friends = state.value ?? []
        let query = searchText.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return friends }
        return friends.filter {
            $0.displayName.localizedCaseInsensitiveContains(query)
                || ($0.email?.localizedCaseInsensitiveContains(query) ?? false)
        }
    }

    func remove(_ friend: Friend) async {
        do {
            try await repository.removeFriend(id: friend.id)
            await load()
        } catch let error as BackendError {
            actionError = error.userMessage
        } catch {
            actionError = "Couldn't remove that friend."
        }
    }
}
