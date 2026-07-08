import Foundation
import SwiftUI

@MainActor
@Observable
final class TripListViewModel {
    private let tripRepository: TripRepository

    var state: LoadState<[Trip]> = .idle

    init(tripRepository: TripRepository) {
        self.tripRepository = tripRepository
    }

    func load() async {
        if state.value == nil { state = .loading }
        do {
            let trips = try await tripRepository.trips()
            state = .loaded(trips)
        } catch let error as BackendError {
            state = .failed(error.userMessage)
        } catch {
            state = .failed("Couldn't load your trips. Pull to try again.")
        }
    }

    func delete(trip: Trip) async {
        do {
            try await tripRepository.delete(tripID: trip.id)
            await load()
        } catch let error as BackendError {
            state = .failed(error.userMessage)
        } catch {
            state = .failed("Couldn't delete that trip. Try again.")
        }
    }
}
