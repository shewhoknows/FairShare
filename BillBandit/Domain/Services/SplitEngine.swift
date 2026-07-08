import Foundation

/// Turns one expense into exact per-person owed amounts, in minor units.
///
/// Guarantees, for any valid expense:
///  * the per-person amounts sum EXACTLY to the expense amount;
///  * rounding is deterministic (largest remainder, ties broken by stable
///    participant order) so the same expense always splits the same way.
public enum SplitEngine {

    public enum SplitError: Error, Equatable {
        case noParticipants
        case nonPositiveAmount
        case invalidWeights(String)
    }

    /// Computes what each included participant owes for an expense.
    /// - Returns: participant id → owed minor units. Participants not
    ///   included owe nothing and are absent from the result.
    public static func owedAmounts(for expense: Expense) throws -> [String: Int] {
        let total = expense.amount.minorUnits
        guard total > 0 else { throw SplitError.nonPositiveAmount }

        switch expense.splitMethod {
        case .payerOnly:
            // Personal spend: the payer owes their own expense in full.
            return [expense.paidByParticipantID: total]

        case .equal:
            let ids = orderedUnique(expense.includedParticipantIDs)
            guard !ids.isEmpty else { throw SplitError.noParticipants }
            let weights = Dictionary(uniqueKeysWithValues: ids.map { ($0, 1) })
            return distribute(total: total, weights: weights, order: ids)

        case .shares(let shares):
            let ids = orderedUnique(expense.includedParticipantIDs)
            guard !ids.isEmpty else { throw SplitError.noParticipants }
            var weights: [String: Int] = [:]
            for id in ids {
                guard let share = shares[id], share > 0 else {
                    throw SplitError.invalidWeights("Every included person needs at least 1 share.")
                }
                weights[id] = share
            }
            return distribute(total: total, weights: weights, order: ids)

        case .percentages(let basisPoints):
            let ids = orderedUnique(expense.includedParticipantIDs)
            guard !ids.isEmpty else { throw SplitError.noParticipants }
            var weights: [String: Int] = [:]
            var sum = 0
            for id in ids {
                guard let bp = basisPoints[id], bp > 0 else {
                    throw SplitError.invalidWeights("Every included person needs a percentage above zero.")
                }
                weights[id] = bp
                sum += bp
            }
            guard sum == 10_000 else {
                throw SplitError.invalidWeights("Percentages must add up to exactly 100%.")
            }
            return distribute(total: total, weights: weights, order: ids)

        case .exactAmounts(let amounts):
            let ids = orderedUnique(expense.includedParticipantIDs)
            guard !ids.isEmpty else { throw SplitError.noParticipants }
            var result: [String: Int] = [:]
            var sum = 0
            for id in ids {
                guard let amount = amounts[id], amount >= 0 else {
                    throw SplitError.invalidWeights("Every included person needs an amount.")
                }
                result[id] = amount
                sum += amount
            }
            guard sum == total else {
                throw SplitError.invalidWeights("The custom amounts must add up to the expense total.")
            }
            return result
        }
    }

    // MARK: - Largest-remainder distribution

    /// Splits `total` proportionally to integer `weights`, assigning leftover
    /// minor units (at most one each) to the largest remainders first; ties go
    /// to the earlier participant in `order`. Result always sums to `total`.
    static func distribute(total: Int, weights: [String: Int], order: [String]) -> [String: Int] {
        let weightSum = weights.values.reduce(0, +)
        guard weightSum > 0 else { return [:] }

        var result: [String: Int] = [:]
        var remainders: [(id: String, remainder: Int, index: Int)] = []
        var assigned = 0

        for (index, id) in order.enumerated() {
            let weight = weights[id] ?? 0
            let product = total * weight
            let base = product / weightSum
            let remainder = product % weightSum
            result[id] = base
            assigned += base
            remainders.append((id, remainder, index))
        }

        var leftover = total - assigned
        remainders.sort { lhs, rhs in
            if lhs.remainder != rhs.remainder { return lhs.remainder > rhs.remainder }
            return lhs.index < rhs.index
        }
        var cursor = 0
        while leftover > 0 && !remainders.isEmpty {
            let id = remainders[cursor % remainders.count].id
            result[id, default: 0] += 1
            leftover -= 1
            cursor += 1
        }
        return result
    }

    static func orderedUnique(_ ids: [String]) -> [String] {
        var seen = Set<String>()
        return ids.filter { seen.insert($0).inserted }
    }
}
