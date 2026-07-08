import Foundation
import SwiftUI

/// Drives the add/edit expense form: field state, split-method inputs,
/// validation, and saving through the expense repository.
@MainActor
@Observable
final class ExpenseFormViewModel {

    enum MethodChoice: String, CaseIterable, Identifiable {
        case equal = "Equal"
        case exact = "Exact"
        case percent = "Percent"
        case shares = "Shares"
        case payerOnly = "Personal"
        var id: String { rawValue }
    }

    let trip: Trip
    let existing: Expense?
    private let repository: ExpenseRepository

    // Form fields
    var title: String
    var amountText: String
    var payerID: String
    var date: Date
    var category: ExpenseCategory
    var notes: String
    var includedIDs: Set<String>
    var methodChoice: MethodChoice
    /// Per-participant text inputs for exact amounts ("450.50") and
    /// percentages ("33.33"); integer share counts for shares.
    var exactTexts: [String: String] = [:]
    var percentTexts: [String: String] = [:]
    var shareCounts: [String: Int] = [:]

    var saveState: SaveState = .idle
    var problems: [ExpenseValidator.Problem] = []

    init(trip: Trip, existing: Expense?, repository: ExpenseRepository) {
        self.trip = trip
        self.existing = existing
        self.repository = repository

        let selectable = trip.activeParticipants
        if let expense = existing {
            title = expense.title
            amountText = Self.editableAmount(expense.amount)
            payerID = expense.paidByParticipantID
            date = expense.date
            category = expense.category
            notes = expense.notes ?? ""
            includedIDs = Set(expense.includedParticipantIDs)
            switch expense.splitMethod {
            case .equal:
                methodChoice = .equal
            case .payerOnly:
                methodChoice = .payerOnly
            case .exactAmounts(let amounts):
                methodChoice = .exact
                for (id, minor) in amounts {
                    exactTexts[id] = Self.editableAmount(Money(minorUnits: minor, currency: expense.amount.currency))
                }
            case .percentages(let bps):
                methodChoice = .percent
                for (id, bp) in bps {
                    percentTexts[id] = ExpenseValidator.formatBasisPoints(bp)
                }
            case .shares(let shares):
                methodChoice = .shares
                shareCounts = shares
            }
        } else {
            title = ""
            amountText = ""
            payerID = selectable.first?.id ?? ""
            date = Date()
            category = .food
            notes = ""
            includedIDs = Set(selectable.map(\.id))
            methodChoice = .equal
        }
    }

    var isEditing: Bool { existing != nil }

    /// People who can pay or be included: everyone not removed.
    var selectableParticipants: [TripParticipant] {
        trip.activeParticipants
    }

    // MARK: - Amount parsing

    static func parseAmount(_ text: String) -> Decimal? {
        let cleaned = text
            .replacingOccurrences(of: ",", with: "")
            .trimmingCharacters(in: .whitespaces)
        guard !cleaned.isEmpty else { return nil }
        return Decimal(string: cleaned, locale: Locale(identifier: "en_US_POSIX"))
    }

    static func editableAmount(_ money: Money) -> String {
        let value = money.majorValue
        return "\(value)"
    }

    var parsedAmount: Money? {
        guard let decimal = Self.parseAmount(amountText), decimal > 0 else { return nil }
        return Money(major: decimal, currency: trip.currency)
    }

    // MARK: - Build + validate + save

    func buildExpense() -> Expense? {
        guard let amount = parsedAmount else { return nil }

        let included = selectableParticipants.map(\.id).filter { includedIDs.contains($0) }

        let method: SplitMethod
        switch methodChoice {
        case .equal:
            method = .equal
        case .payerOnly:
            method = .payerOnly
        case .exact:
            var amounts: [String: Int] = [:]
            for id in included {
                if let decimal = Self.parseAmount(exactTexts[id] ?? "") {
                    amounts[id] = Money(major: decimal, currency: trip.currency).minorUnits
                }
            }
            method = .exactAmounts(amounts)
        case .percent:
            var bps: [String: Int] = [:]
            for id in included {
                if let decimal = Self.parseAmount(percentTexts[id] ?? "") {
                    let scaled = NSDecimalNumber(decimal: decimal * 100).doubleValue
                    bps[id] = Int(scaled.rounded())
                }
            }
            method = .percentages(bps)
        case .shares:
            var shares: [String: Int] = [:]
            for id in included {
                shares[id] = shareCounts[id] ?? 1
            }
            method = .shares(shares)
        }

        return Expense(
            id: existing?.id ?? UUID().uuidString,
            tripID: trip.id,
            title: title,
            amount: amount,
            paidByParticipantID: payerID,
            date: date,
            category: category,
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : notes,
            includedParticipantIDs: included,
            splitMethod: method,
            createdAt: existing?.createdAt ?? Date()
        )
    }

    /// Live preview of what each person would owe, for the form footer.
    var splitPreview: [(name: String, amount: Money)]? {
        guard let expense = buildExpense(),
              ExpenseValidator.validate(expense, in: trip).isEmpty,
              let owed = try? SplitEngine.owedAmounts(for: expense)
        else { return nil }
        return selectableParticipants
            .filter { owed[$0.id] != nil }
            .map { ($0.displayName, Money(minorUnits: owed[$0.id] ?? 0, currency: trip.currency)) }
    }

    func save() async -> Bool {
        guard let expense = buildExpense() else {
            problems = [
                .init(field: .amount, message: "Enter an amount above zero, like 450 or 450.50."),
            ]
            return false
        }
        problems = ExpenseValidator.validate(expense, in: trip)
        guard problems.isEmpty else { return false }

        saveState = .saving
        do {
            _ = try await repository.save(expense)
            saveState = .saved
            return true
        } catch let error as BackendError {
            saveState = .failed(error.userMessage)
            return false
        } catch {
            saveState = .failed("Couldn't save the expense. It's still on this screen — try again.")
            return false
        }
    }
}
