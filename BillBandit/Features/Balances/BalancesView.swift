import SwiftUI

/// Who's up, who's down, and the simplified way to settle.
struct BalancesView: View {
    @Bindable var model: TripDashboardViewModel

    var body: some View {
        ZStack {
            BBColor.cobalt.ignoresSafeArea()
            if let trip = model.trip, let summary = model.summary {
                ScrollView {
                    VStack(spacing: BBLayout.spacingM) {
                        ReceiptCard {
                            VStack(alignment: .leading, spacing: BBLayout.spacingS) {
                                Text("Net balances").receiptLabelStyle()
                                Rectangle().fill(BBColor.paperLine).frame(height: 1)
                                if summary.balances.allSatisfy({ $0.paid == 0 && $0.owes == 0 }) {
                                    BBEmptyState(
                                        title: "Nothing to balance",
                                        message: "Add some expenses first — then we'll tell you who owes whom."
                                    )
                                } else {
                                    ForEach(visibleBalances(summary), id: \.participantID) { balance in
                                        BalanceRow(
                                            name: model.participantName(balance.participantID),
                                            balance: balance,
                                            currency: trip.currency
                                        )
                                    }
                                }
                            }
                        }

                        ReceiptCard {
                            VStack(alignment: .leading, spacing: BBLayout.spacingS) {
                                HStack {
                                    Text("Simplest way to settle").receiptLabelStyle()
                                    Spacer()
                                    if summary.settlements.isEmpty && summary.totalSpend > 0 {
                                        StampBadge("all square", tone: .green)
                                    }
                                }
                                Rectangle().fill(BBColor.paperLine).frame(height: 1)
                                if summary.settlements.isEmpty {
                                    Text(summary.totalSpend == 0
                                         ? "No expenses, no debts. Suspiciously peaceful."
                                         : "Everyone is even. Frame this receipt.")
                                        .font(BBFont.body)
                                        .foregroundStyle(BBColor.inkFaded)
                                } else {
                                    ForEach(summary.settlements) { instruction in
                                        SettlementRow(
                                            fromName: model.participantName(instruction.fromParticipantID),
                                            toName: model.participantName(instruction.toParticipantID),
                                            amount: Money(minorUnits: instruction.amountMinorUnits, currency: trip.currency)
                                        )
                                    }
                                    Text("\(summary.settlements.count) payment\(summary.settlements.count == 1 ? "" : "s") settles the whole trip.")
                                        .font(BBFont.caption)
                                        .foregroundStyle(BBColor.inkFaded)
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
        .navigationTitle("Balances")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(BBColor.cobaltDeep, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
    }

    /// Hide rows for people with zero activity (e.g. someone added but not
    /// yet part of any expense), but keep anyone with history.
    func visibleBalances(_ summary: TripLedgerSummary) -> [ParticipantBalance] {
        summary.balances.filter { $0.paid != 0 || $0.owes != 0 }
    }
}

#Preview {
    let env = AppEnvironment.preview()
    let model = TripDashboardViewModel(tripID: "trip-goa", environment: env)
    return NavigationStack {
        BalancesView(model: model)
    }
    .environment(env)
    .task { await model.load() }
}
