import Foundation
import SwiftUI

/// Loads a trip with its expenses and keeps the computed ledger summary in
/// sync. Shared by the dashboard, ledger, balances and final bill screens.
@MainActor
@Observable
final class TripDashboardViewModel {
    let tripID: String
    private let trips: TripRepository
    private let expensesRepo: ExpenseRepository

    private(set) var trip: Trip?
    private(set) var expenses: [Expense] = []
    private(set) var summary: TripLedgerSummary?
    private(set) var loadError: String?
    private(set) var isLoading = false
    var actionError: String?

    init(tripID: String, trips: TripRepository, expenses: ExpenseRepository) {
        self.tripID = tripID
        self.trips = trips
        self.expensesRepo = expenses
    }

    convenience init(tripID: String, environment: AppEnvironment) {
        self.init(tripID: tripID, trips: environment.services.trips, expenses: environment.services.expenses)
    }

    /// Participant ids referenced by any expense — these must never be
    /// deleted outright from the trip.
    var expenseReferencedParticipantIDs: Set<String> {
        var ids = Set<String>()
        for expense in expenses {
            ids.insert(expense.paidByParticipantID)
            ids.formUnion(expense.includedParticipantIDs)
        }
        return ids
    }

    func load() async {
        if trip == nil { isLoading = true }
        defer { isLoading = false }
        do {
            let loadedTrip = try await trips.trip(id: tripID)
            let loadedExpenses = try await expensesRepo.expenses(tripID: tripID)
            trip = loadedTrip
            expenses = loadedExpenses
            summary = try SettlementEngine.summarize(trip: loadedTrip, expenses: loadedExpenses)
            loadError = nil
        } catch let error as BackendError {
            loadError = error.userMessage
        } catch {
            loadError = "Couldn't load this trip. Pull to try again."
        }
    }

    func deleteExpense(_ expense: Expense) async {
        do {
            try await expensesRepo.delete(expenseID: expense.id, tripID: tripID)
            await load()
        } catch let error as BackendError {
            actionError = error.userMessage
        } catch {
            actionError = "Couldn't delete that expense."
        }
    }

    func setStatus(_ status: Trip.Status) async {
        guard var trip else { return }
        trip.status = status
        do {
            self.trip = try await trips.update(trip)
            await load()
        } catch let error as BackendError {
            actionError = error.userMessage
        } catch {
            actionError = "Couldn't update the trip."
        }
    }

    func saveParticipants(_ participants: [TripParticipant]) async {
        guard var trip else { return }
        trip.participants = participants
        do {
            self.trip = try await trips.update(trip)
            await load()
        } catch let error as BackendError {
            actionError = error.userMessage
        } catch {
            actionError = "Couldn't save the people on this trip."
        }
    }

    func deleteTrip() async -> Bool {
        do {
            try await trips.delete(tripID: tripID)
            return true
        } catch let error as BackendError {
            actionError = error.userMessage
            return false
        } catch {
            actionError = "Couldn't delete the trip."
            return false
        }
    }

    // MARK: - Display helpers

    func participantName(_ id: String) -> String {
        trip?.displayName(forParticipantID: id) ?? "Someone"
    }

    var totalSpend: Money {
        guard let trip else { return .zero(.inr) }
        return Money(minorUnits: summary?.totalSpend ?? 0, currency: trip.currency)
    }
}
