import Foundation

/// Validates an expense before it is saved. Returns human-friendly problems
/// the form can show directly next to the offending field.
public enum ExpenseValidator {

    public struct Problem: Identifiable, Hashable, Sendable {
        public enum Field: String, Sendable {
            case title, amount, participants, split, payer, currency
        }
        public let field: Field
        public let message: String
        public var id: String { "\(field.rawValue):\(message)" }
    }

    public static func validate(_ expense: Expense, in trip: Trip) -> [Problem] {
        var problems: [Problem] = []

        let title = expense.title.trimmingCharacters(in: .whitespacesAndNewlines)
        if title.isEmpty {
            problems.append(Problem(field: .title, message: "Give this expense a name — even \"snacks\" works."))
        }

        if expense.amount.minorUnits <= 0 {
            problems.append(Problem(field: .amount, message: "The amount needs to be more than zero."))
        }

        if expense.amount.currency != trip.currency {
            problems.append(Problem(
                field: .currency,
                message: "This trip runs in \(trip.currency.rawValue). Expenses can't mix currencies."
            ))
        }

        if trip.participant(withID: expense.paidByParticipantID) == nil {
            problems.append(Problem(field: .payer, message: "Pick who paid for this."))
        }

        let included = SplitEngine.orderedUnique(expense.includedParticipantIDs)
        let requiresIncluded: Bool
        switch expense.splitMethod {
        case .payerOnly: requiresIncluded = false
        default: requiresIncluded = true
        }

        if requiresIncluded && included.isEmpty {
            problems.append(Problem(field: .participants, message: "Include at least one person in the split."))
        }
        for id in included where trip.participant(withID: id) == nil {
            problems.append(Problem(field: .participants, message: "One of the included people is no longer on this trip."))
            break
        }

        switch expense.splitMethod {
        case .equal, .payerOnly:
            break
        case .exactAmounts(let amounts):
            let sum = included.compactMap { amounts[$0] }.reduce(0, +)
            let missing = included.contains { amounts[$0] == nil || amounts[$0]! < 0 }
            if missing {
                problems.append(Problem(field: .split, message: "Enter an amount for everyone included."))
            } else if sum != expense.amount.minorUnits {
                let diff = Money(minorUnits: expense.amount.minorUnits - sum, currency: expense.amount.currency)
                problems.append(Problem(field: .split, message: "The amounts are off by \(diff.formatted). They must add up to the total."))
            }
        case .percentages(let basisPoints):
            let missing = included.contains { basisPoints[$0] == nil || basisPoints[$0]! <= 0 }
            let sum = included.compactMap { basisPoints[$0] }.reduce(0, +)
            if missing {
                problems.append(Problem(field: .split, message: "Enter a percentage for everyone included."))
            } else if sum != 10_000 {
                problems.append(Problem(field: .split, message: "Percentages add up to \(Self.formatBasisPoints(sum))%. They must total exactly 100%."))
            }
        case .shares(let shares):
            if included.contains(where: { (shares[$0] ?? 0) <= 0 }) {
                problems.append(Problem(field: .split, message: "Everyone included needs at least 1 share."))
            }
        }

        return problems
    }

    static func formatBasisPoints(_ bp: Int) -> String {
        let whole = bp / 100
        let frac = bp % 100
        return frac == 0 ? "\(whole)" : String(format: "%d.%02d", whole, frac)
    }
}

/// Validates trip fields before save.
public enum TripValidator {
    public static func validate(name: String, startDate: Date, endDate: Date) -> [String] {
        var problems: [String] = []
        if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            problems.append("Your trip needs a name. \"Goa, again\" is a fine name.")
        }
        if endDate < startDate {
            problems.append("The trip can't end before it starts.")
        }
        return problems
    }
}
