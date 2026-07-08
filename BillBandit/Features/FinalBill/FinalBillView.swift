import SwiftUI

/// The satisfying end of a trip: the full bill, the settlement plan, the
/// FINALIZED stamp, and a share button for the group chat.
struct FinalBillView: View {
    @Bindable var model: TripDashboardViewModel

    @State private var showingFinalizeConfirm = false

    var body: some View {
        ZStack {
            BBColor.cobalt.ignoresSafeArea()
            if let trip = model.trip, let summary = model.summary {
                ScrollView {
                    VStack(spacing: BBLayout.spacingM) {
                        billCard(trip: trip, summary: summary)

                        if trip.isFinalized {
                            ShareLink(item: TripSummaryComposer.summaryText(trip: trip, summary: summary)) {
                                Label("Share the final bill", systemImage: "square.and.arrow.up")
                            }
                            .buttonStyle(.bbPrimaryInverted)

                            Button("Reopen trip") {
                                Task { await model.setStatus(.active) }
                            }
                            .buttonStyle(.bbSecondaryOnCobalt)
                        } else {
                            Button {
                                showingFinalizeConfirm = true
                            } label: {
                                Label("Finalize trip", systemImage: "seal.fill")
                            }
                            .buttonStyle(.bbPrimaryInverted)

                            ShareLink(item: TripSummaryComposer.summaryText(trip: trip, summary: summary)) {
                                Label("Share summary so far", systemImage: "square.and.arrow.up")
                            }
                            .buttonStyle(.bbSecondaryOnCobalt)
                        }
                    }
                    .padding()
                }
            } else {
                ProgressView().tint(BBColor.onCobalt)
            }
        }
        .navigationTitle("Final bill")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(BBColor.cobaltDeep, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .confirmationDialog(
            "Finalize this trip?",
            isPresented: $showingFinalizeConfirm,
            titleVisibility: .visible
        ) {
            Button("Stamp it — finalize") {
                Task { await model.setStatus(.finalized) }
            }
            Button("Not yet", role: .cancel) {}
        } message: {
            Text("The ledger locks against accidental edits. You can reopen it any time.")
        }
    }

    func billCard(trip: Trip, summary: TripLedgerSummary) -> some View {
        ReceiptCard {
            VStack(alignment: .leading, spacing: BBLayout.spacingS) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(trip.name)
                            .font(BBFont.handwrittenLarge)
                            .foregroundStyle(BBColor.inkBlue)
                        if let destination = trip.destination, !destination.isEmpty {
                            Text(destination)
                                .font(BBFont.handwrittenSmall)
                                .foregroundStyle(BBColor.inkFaded)
                        }
                    }
                    Spacer()
                    RaccoonMascot(size: 44)
                }

                Rectangle().fill(BBColor.paperLine).frame(height: 1)

                Text("The bill").receiptLabelStyle()
                AmountRow("Total trip spend", amount: model.totalSpend, emphasized: true)

                ForEach(summary.balances.filter { $0.paid != 0 || $0.owes != 0 }, id: \.participantID) { balance in
                    AmountRow(
                        "\(model.participantName(balance.participantID)) paid",
                        amount: Money(minorUnits: balance.paid, currency: trip.currency)
                    )
                }

                Rectangle().fill(BBColor.paperLine).frame(height: 1)
                    .padding(.vertical, 4)

                Text("To settle up").receiptLabelStyle()
                if summary.settlements.isEmpty {
                    Text(summary.totalSpend == 0 ? "Nothing on the books." : "All square already. ✅")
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
                }

                if trip.isFinalized {
                    HStack {
                        Spacer()
                        StampBadge("finalized · all accounted for", tone: .red)
                            .scaleEffect(1.15)
                            .padding(.top, BBLayout.spacingS)
                        Spacer()
                    }
                }
            }
        }
    }
}

#Preview {
    let env = AppEnvironment.preview()
    let model = TripDashboardViewModel(tripID: "trip-manali", environment: env)
    return NavigationStack {
        FinalBillView(model: model)
    }
    .environment(env)
    .task { await model.load() }
}
