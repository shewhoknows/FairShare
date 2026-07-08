import Foundation

/// How an expense is divided between its included participants.
///
/// The associated values map participant ids to their weights/amounts. All
/// interpretation and rounding lives in `SplitEngine`; validation lives in
/// `ExpenseValidator`.
public enum SplitMethod: Hashable, Codable, Sendable {
    /// Everyone included owes the same share (rounding spread deterministically).
    case equal
    /// Exact minor-unit amounts per participant. Must total the expense amount.
    case exactAmounts([String: Int])
    /// Percentages per participant, in basis points (10000 = 100%) so that
    /// 33.33% is representable exactly. Must total 10000.
    case percentages([String: Int])
    /// Weighted shares — A has 2 shares, B has 1 share. Any positive integers.
    case shares([String: Int])
    /// The payer keeps the whole expense. Personal spend inside a trip:
    /// counts toward trip totals but moves no balances.
    case payerOnly

    public var displayName: String {
        switch self {
        case .equal: return "Equal"
        case .exactAmounts: return "Exact amounts"
        case .percentages: return "Percentages"
        case .shares: return "Shares"
        case .payerOnly: return "Payer only"
        }
    }

    // MARK: - Codable (explicit, stable wire format for the backend)

    private enum CodingKeys: String, CodingKey {
        case type, values
    }

    private enum Kind: String, Codable {
        case equal, exactAmounts, percentages, shares, payerOnly
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let kind = try container.decode(Kind.self, forKey: .type)
        switch kind {
        case .equal:
            self = .equal
        case .exactAmounts:
            self = .exactAmounts(try container.decode([String: Int].self, forKey: .values))
        case .percentages:
            self = .percentages(try container.decode([String: Int].self, forKey: .values))
        case .shares:
            self = .shares(try container.decode([String: Int].self, forKey: .values))
        case .payerOnly:
            self = .payerOnly
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .equal:
            try container.encode(Kind.equal, forKey: .type)
        case .exactAmounts(let values):
            try container.encode(Kind.exactAmounts, forKey: .type)
            try container.encode(values, forKey: .values)
        case .percentages(let values):
            try container.encode(Kind.percentages, forKey: .type)
            try container.encode(values, forKey: .values)
        case .shares(let values):
            try container.encode(Kind.shares, forKey: .type)
            try container.encode(values, forKey: .values)
        case .payerOnly:
            try container.encode(Kind.payerOnly, forKey: .type)
        }
    }
}
