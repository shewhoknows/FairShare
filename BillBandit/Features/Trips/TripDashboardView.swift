import SwiftUI

/// The trip hub: header receipt, totals, quick actions, recent ledger lines,
/// and doors into the full ledger, balances, final bill, and people screens.
struct TripDashboardView: View {
    let tripID: String

    @Environment(AppEnvironment.self) private var appEnvironment
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss

    @State private var model: TripDashboardViewModel?
    @State private var showingAddExpense = false
    @State private var showingEdit = false
    @State private var showingPeople = false
    @State private var showingShareInvite = false
    @State private var showingDeleteConfirm = false
    @State private var editedParticipants: [TripParticipant] = []

    var body: some View {
        ZStack {
            BBColor.cobalt.ignoresSafeArea()
            if let model, let trip = model.trip {
                loadedBody(model: model, trip: trip)
            } else if let model, let error = model.loadError {
                ReceiptCard {
                    BBEmptyState(title: "Couldn't open this trip", message: error, actionTitle: "Try again") {
                        Task { await model.load() }
                    }
                }
                .padding()
            } else {
                ProgressView("Opening the ledger…")
                    .tint(BBColor.onCobalt)
                    .foregroundStyle(BBColor.onCobalt)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(BBColor.cobaltDeep, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbar { toolbarContent }
        .task {
            if model == nil {
                model = TripDashboardViewModel(tripID: tripID, environment: appEnvironment)
            }
            await model?.load()
        }
        .sheet(isPresented: $showingAddExpense, onDismiss: reload) {
            if let trip = model?.trip {
                ExpenseFormView(trip: trip, existing: nil)
            }
        }
        .sheet(isPresented: $showingEdit, onDismiss: reload) {
            if let trip = model?.trip {
                TripFormView(
                    mode: .edit(trip),
                    lockedParticipantIDs: model?.expenseReferencedParticipantIDs ?? []
                )
            }
        }
        .sheet(isPresented: $showingPeople, onDismiss: savePeople) {
            AddParticipantsView(
                participants: $editedParticipants,
                lockedParticipantIDs: model?.expenseReferencedParticipantIDs ?? []
            )
        }
        .sheet(isPresented: $showingShareInvite) {
            if let trip = model?.trip {
                ShareTripInviteView(trip: trip)
            }
        }
        .confirmationDialog(
            "Delete this trip?",
            isPresented: $showingDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete trip and all its expenses", role: .destructive) {
                Task {
                    if await model?.deleteTrip() == true { dismiss() }
                }
            }
            Button("Keep it", role: .cancel) {}
        } message: {
            Text("This shreds the whole receipt — every expense goes with it. There's no undo.")
        }
        .alert(
            "That didn't work",
            isPresented: Binding(
                get: { model?.actionError != nil },
                set: { if !$0 { model?.actionError = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model?.actionError ?? "")
        }
    }

    @ToolbarContentBuilder
    var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Button {
                    showingEdit = true
                } label: {
                    Label("Edit trip", systemImage: "pencil")
                }
                Button {
                    openPeople()
                } label: {
                    Label("Manage people", systemImage: "person.2")
                }
                Button {
                    showingShareInvite = true
                } label: {
                    Label("Share invite link", systemImage: "square.and.arrow.up")
                }
                Divider()
                Button(role: .destructive) {
                    showingDeleteConfirm = true
                } label: {
                    Label("Delete trip", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .tint(BBColor.onCobalt)
        }
    }

    func reload() {
        Task { await model?.load() }
    }

    func openPeople() {
        editedParticipants = model?.trip?.participants ?? []
        showingPeople = true
    }

    func savePeople() {
        guard let model, model.trip != nil else { return }
        Task { await model.saveParticipants(editedParticipants) }
    }

    // MARK: - Loaded content

    func loadedBody(model: TripDashboardViewModel, trip: Trip) -> some View {
        ScrollView {
            VStack(spacing: BBLayout.spacingM) {
                headerCard(trip: trip, model: model)

                if trip.isFinalized {
                    finalizedCard(trip: trip)
                } else {
                    Button {
                        showingAddExpense = true
                    } label: {
                        Label("Add expense", systemImage: "plus.circle.fill")
                    }
                    .buttonStyle(.bbPrimaryInverted)
                }

                navigationCards(trip: trip, model: model)
                recentExpenses(trip: trip, model: model)
            }
            .padding()
        }
        .refreshable { await model.load() }
        .navigationTitle(trip.name)
    }

    func headerCard(trip: Trip, model: TripDashboardViewModel) -> some View {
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
                    StampBadge(
                        trip.isFinalized ? "finalized" : "active",
                        tone: trip.isFinalized ? .red : .green
                    )
                }

                Rectangle().fill(BBColor.paperLine).frame(height: 1)

                AmountRow("Total trip spend", amount: model.totalSpend, emphasized: true)

                HStack(spacing: BBLayout.spacingS) {
                    Image(systemName: "person.2.fill")
                        .font(.caption)
                        .foregroundStyle(BBColor.inkFaded)
                    Text("\(trip.activeParticipants.count) people · \(model.expenses.count) expenses")
                        .receiptLabelStyle()
                    Spacer()
                }
            }
        }
    }

    func finalizedCard(trip: Trip) -> some View {
        ReceiptCard(showsPerforation: false) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("This trip is stamped and sealed.")
                        .font(BBFont.cardTitle)
                        .foregroundStyle(BBColor.ink)
                    Text("Reopen it to make changes.")
                        .font(BBFont.caption)
                        .foregroundStyle(BBColor.inkFaded)
                }
                Spacer()
                Button("Reopen") {
                    Task { await model?.setStatus(.active) }
                }
                .buttonStyle(.bbSecondary)
                .frame(width: 110)
            }
        }
    }

    func navigationCards(trip: Trip, model: TripDashboardViewModel) -> some View {
        VStack(spacing: BBLayout.spacingS) {
            NavigationLink {
                LedgerView(model: model)
            } label: {
                dashboardLink(icon: "list.bullet.rectangle", title: "Ledger", subtitle: "Every expense, line by line")
            }
            NavigationLink {
                BalancesView(model: model)
            } label: {
                dashboardLink(icon: "scalemass", title: "Balances", subtitle: "Who's up, who's down")
            }
            NavigationLink {
                FinalBillView(model: model)
            } label: {
                dashboardLink(icon: "seal", title: "Final bill", subtitle: trip.isFinalized ? "View the stamped bill" : "Settle up and finalize")
            }
        }
        .buttonStyle(.plain)
    }

    func dashboardLink(icon: String, title: String, subtitle: String) -> some View {
        ReceiptCard(showsPerforation: false) {
            HStack(spacing: BBLayout.spacingM) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(BBColor.cobalt)
                    .frame(width: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(BBFont.cardTitle).foregroundStyle(BBColor.ink)
                    Text(subtitle).font(BBFont.caption).foregroundStyle(BBColor.inkFaded)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.bold())
                    .foregroundStyle(BBColor.inkFaded)
            }
        }
    }

    func recentExpenses(trip: Trip, model: TripDashboardViewModel) -> some View {
        ReceiptCard {
            VStack(alignment: .leading, spacing: BBLayout.spacingS) {
                Text("Latest on the ledger")
                    .receiptLabelStyle()
                Rectangle().fill(BBColor.paperLine).frame(height: 1)
                if model.expenses.isEmpty {
                    BBEmptyState(
                        title: "Nothing yet",
                        message: "Add the first expense and the raccoon starts counting."
                    )
                } else {
                    ForEach(model.expenses.prefix(4)) { expense in
                        VStack(alignment: .leading, spacing: 2) {
                            AmountRow(expense.title, amount: expense.amount)
                            Text("paid by \(model.participantName(expense.paidByParticipantID))")
                                .font(BBFont.caption)
                                .foregroundStyle(BBColor.inkFaded)
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
        }
    }
}

#Preview {
    let env = AppEnvironment.preview()
    let session = SessionStore(environment: env)
    return NavigationStack {
        TripDashboardView(tripID: "trip-goa")
    }
    .environment(env)
    .environment(session)
    .task { await session.signInAsDevelopmentUser() }
}
