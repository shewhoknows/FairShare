import Foundation

public enum ExpenseCategory: String, Codable, CaseIterable, Hashable, Sendable {
    case food = "Food"
    case stay = "Stay"
    case transport = "Transport"
    case activities = "Activities"
    case shopping = "Shopping"
    case tickets = "Tickets"
    case other = "Other"

    public var symbolName: String {
        switch self {
        case .food: return "fork.knife"
        case .stay: return "bed.double"
        case .transport: return "car"
        case .activities: return "figure.hiking"
        case .shopping: return "bag"
        case .tickets: return "ticket"
        case .other: return "sparkles"
        }
    }
}

/// One line on the trip receipt.
public struct Expense: Identifiable, Hashable, Codable, Sendable {
    public var id: String
    public var tripID: String
    public var title: String
    public var amount: Money
    /// Participant id of who paid. The payer does not have to be included in
    /// the split — paying on behalf of others is a first-class case.
    public var paidByParticipantID: String
    public var date: Date
    public var category: ExpenseCategory
    public var notes: String?
    /// Participant ids the expense is split across.
    public var includedParticipantIDs: [String]
    public var splitMethod: SplitMethod
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: String = UUID().uuidString,
        tripID: String,
        title: String,
        amount: Money,
        paidByParticipantID: String,
        date: Date = Date(),
        category: ExpenseCategory = .other,
        notes: String? = nil,
        includedParticipantIDs: [String],
        splitMethod: SplitMethod = .equal,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.tripID = tripID
        self.title = title
        self.amount = amount
        self.paidByParticipantID = paidByParticipantID
        self.date = date
        self.category = category
        self.notes = notes
        self.includedParticipantIDs = includedParticipantIDs
        self.splitMethod = splitMethod
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
