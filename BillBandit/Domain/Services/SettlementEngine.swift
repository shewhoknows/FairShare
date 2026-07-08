import Foundation

/// Per-person totals for one trip, all in minor units of the trip currency.
public struct ParticipantBalance: Identifiable, Hashable, Sendable {
    public let participantID: String
    /// Total this person paid out of pocket.
    public let paid: Int
    /// Total of their shares across all expenses.
    public let owes: Int
    /// paid − owes. Positive = the trip owes them; negative = they owe the trip.
    public var net: Int { paid - owes }

    public var id: String { participantID }
}

/// "A pays B ₹1,250" — one instruction in the simplified settlement plan.
public struct SettlementInstruction: Identifiable, Hashable, Sendable {
    public let fromParticipantID: String
    public let toParticipantID: String
    public let amountMinorUnits: Int

    public var id: String { "\(fromParticipantID)->\(toParticipantID):\(amountMinorUnits)" }
}

/// Everything the ledger, balances and final bill screens need, computed in
/// one pass from raw expenses. Pure and deterministic; heavily unit-tested.
public struct TripLedgerSummary: Sendable {
    public let currency: Currency
    public let totalSpend: Int
    public let balances: [ParticipantBalance]
    public let settlements: [SettlementInstruction]

    public func balance(for participantID: String) -> ParticipantBalance? {
        balances.first { $0.participantID == participantID }
    }
}

public enum SettlementEngine {

    /// Computes paid/owes/net for every participant referenced by any expense
    /// or present on the trip, then a simplified settlement plan.
    ///
    /// Invariant: the nets of all participants sum to exactly zero, because
    /// every expense's shares sum exactly to its amount (SplitEngine
    /// guarantee) and the payer is credited exactly the amount.
    public static func summarize(trip: Trip, expenses: [Expense]) throws -> TripLedgerSummary {
        var paid: [String: Int] = [:]
        var owes: [String: Int] = [:]
        var totalSpend = 0

        // Stable participant order: trip order first, then any ids that only
        // appear in expenses (e.g. removed participants kept for history).
        var order = trip.participants.map(\.id)
        var known = Set(order)

        for expense in expenses.sorted(by: { $0.createdAt < $1.createdAt }) {
            let shares = try SplitEngine.owedAmounts(for: expense)
            totalSpend += expense.amount.minorUnits
            paid[expense.paidByParticipantID, default: 0] += expense.amount.minorUnits
            if known.insert(expense.paidByParticipantID).inserted {
                order.append(expense.paidByParticipantID)
            }
            for (participantID, share) in shares {
                owes[participantID, default: 0] += share
                if known.insert(participantID).inserted {
                    order.append(participantID)
                }
            }
        }

        let balances = order.map { id in
            ParticipantBalance(participantID: id, paid: paid[id] ?? 0, owes: owes[id] ?? 0)
        }

        let settlements = simplify(balances: balances)

        return TripLedgerSummary(
            currency: trip.currency,
            totalSpend: totalSpend,
            balances: balances,
            settlements: settlements
        )
    }

    /// Greedy debt simplification: repeatedly match the largest debtor with
    /// the largest creditor. Integer arithmetic, so it terminates with all
    /// balances at exactly zero — no epsilon fudging needed.
    public static func simplify(balances: [ParticipantBalance]) -> [SettlementInstruction] {
        // Deterministic: sort by amount desc, then by id for ties.
        var creditors = balances
            .filter { $0.net > 0 }
            .map { (id: $0.participantID, amount: $0.net) }
        var debtors = balances
            .filter { $0.net < 0 }
            .map { (id: $0.participantID, amount: -$0.net) }

        creditors.sort { $0.amount != $1.amount ? $0.amount > $1.amount : $0.id < $1.id }
        debtors.sort { $0.amount != $1.amount ? $0.amount > $1.amount : $0.id < $1.id }

        var instructions: [SettlementInstruction] = []
        var ci = 0
        var di = 0
        while ci < creditors.count && di < debtors.count {
            let transfer = min(creditors[ci].amount, debtors[di].amount)
            if transfer > 0 {
                instructions.append(
                    SettlementInstruction(
                        fromParticipantID: debtors[di].id,
                        toParticipantID: creditors[ci].id,
                        amountMinorUnits: transfer
                    )
                )
            }
            creditors[ci].amount -= transfer
            debtors[di].amount -= transfer
            if creditors[ci].amount == 0 { ci += 1 }
            if debtors[di].amount == 0 { di += 1 }
        }
        return instructions
    }
}
