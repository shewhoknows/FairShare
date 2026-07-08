import SwiftUI

/// The full expense ledger — a living receipt: every line, who paid,
/// category, date, running total, and edit/delete.
struct LedgerView: View {
    @Bindable var model: TripDashboardViewModel

    @State private var expenseToEdit: Expense?
    @State private var expenseToDelete: Expense?

    var body: some View {
        ZStack {
            BBColor.cobalt.ignoresSafeArea()
            if let trip = model.trip {
                ScrollView {
                    VStack(spacing: BBLayout.spacingM) {
                        ReceiptCard {
                            VStack(alignment: .leading, spacing: BBLayout.spacingS) {
                                HStack {
                                    Text("Trip ledger").receiptLabelStyle()
                                    Spacer()
                                    if trip.isFinalized {
                                        StampBadge("finalized", tone: .red)
                                    }
                                }
                                Rectangle().fill(BBColor.paperLine).frame(height: 1)

                                if model.expenses.isEmpty {
                                    BBEmptyState(
                                        title: "A spotless ledger",
                                        message: "No expenses yet. The raccoon is getting restless."
                                    )
                                } else {
                                    ForEach(groupedByDay, id: \.day) { group in
                                        Text(group.label)
                                            .receiptLabelStyle()
                                            .padding(.top, 6)
                                        ForEach(group.expenses) { expense in
                                            ledgerLine(expense, trip: trip)
                                        }
                                    }

                                    Rectangle().fill(BBColor.paperLine).frame(height: 1)
                                        .padding(.top, 6)
                                    AmountRow("Total", amount: model.totalSpend, emphasized: true)
                                }
                            }
                        }
                    }
                    .padding()
                }
                .refreshable { await model.load() }
            } else {
                ProgressView().tint(BBColor.onCobalt)
            }
        }
        .navigationTitle("Ledger")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(BBColor.cobaltDeep, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .sheet(item: $expenseToEdit, onDismiss: { Task { await model.load() } }) { expense in
            if let trip = model.trip {
                ExpenseFormView(trip: trip, existing: expense)
            }
        }
        .confirmationDialog(
            "Delete \"\(expenseToDelete?.title ?? "")\"?",
            isPresented: Binding(
                get: { expenseToDelete != nil },
                set: { if !$0 { expenseToDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete expense", role: .destructive) {
                if let expense = expenseToDelete {
                    Task { await model.deleteExpense(expense) }
                }
            }
            Button("Keep it", role: .cancel) {}
        } message: {
            Text("Balances will be recalculated without it.")
        }
    }

    func ledgerLine(_ expense: Expense, trip: Trip) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: expense.category.symbolName)
                    .font(.caption)
                    .foregroundStyle(BBColor.cobalt)
                    .frame(width: 18)
                Text(expense.title)
                    .font(BBFont.handwritten)
                    .foregroundStyle(BBColor.inkBlue)
                    .lineLimit(1)
                DottedLeader()
                Text(expense.amount.formatted)
                    .font(BBFont.amount)
                    .foregroundStyle(BBColor.ink)
            }
            HStack {
                Text("paid by \(model.participantName(expense.paidByParticipantID)) · \(splitLabel(expense))")
                    .font(BBFont.caption)
                    .foregroundStyle(BBColor.inkFaded)
                Spacer()
                if !trip.isFinalized {
                    Menu {
                        Button {
                            expenseToEdit = expense
                        } label: {
                            Label("Edit", systemImage: "pencil")
                        }
                        Button(role: .destructive) {
                            expenseToDelete = expense
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.caption)
                            .foregroundStyle(BBColor.inkFaded)
                            .frame(width: 30, height: 22)
                    }
                }
            }
            if let notes = expense.notes, !notes.isEmpty {
                Text(notes)
                    .font(BBFont.handwrittenSmall)
                    .foregroundStyle(BBColor.inkFaded)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 4)
    }

    func splitLabel(_ expense: Expense) -> String {
        switch expense.splitMethod {
        case .equal: return "split equally ×\(expense.includedParticipantIDs.count)"
        case .payerOnly: return "personal"
        case .exactAmounts: return "exact amounts"
        case .percentages: return "by percentage"
        case .shares: return "by shares"
        }
    }

    struct DayGroup {
        let day: Date
        let label: String
        let expenses: [Expense]
    }

    var groupedByDay: [DayGroup] {
        let calendar = Calendar.current
        let groups = Dictionary(grouping: model.expenses) { calendar.startOfDay(for: $0.date) }
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE d MMM"
        return groups.keys.sorted(by: >).map { day in
            DayGroup(
                day: day,
                label: formatter.string(from: day),
                expenses: (groups[day] ?? []).sorted { $0.date > $1.date }
            )
        }
    }
}

#Preview {
    let env = AppEnvironment.preview()
    let model = TripDashboardViewModel(tripID: "trip-goa", environment: env)
    return NavigationStack {
        LedgerView(model: model)
    }
    .environment(env)
    .task { await model.load() }
}
