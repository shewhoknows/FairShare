import SwiftUI

/// All trips, newest first, as a stack of receipts on the cobalt table.
struct TripListView: View {
    @Environment(AppEnvironment.self) private var appEnvironment

    @State private var model: TripListViewModel?
    @State private var showingCreate = false
    @State private var showingJoin = false

    var body: some View {
        NavigationStack {
            ZStack {
                BBColor.cobalt.ignoresSafeArea()
                content
            }
            .navigationTitle("Trips")
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbarBackground(BBColor.cobaltDeep, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showingJoin = true
                    } label: {
                        Label("Join a trip", systemImage: "envelope.open")
                    }
                    .tint(BBColor.onCobalt)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingCreate = true
                    } label: {
                        Label("New trip", systemImage: "plus")
                    }
                    .tint(BBColor.onCobalt)
                }
            }
            .sheet(isPresented: $showingCreate, onDismiss: reload) {
                TripFormView(mode: .create)
            }
            .sheet(isPresented: $showingJoin, onDismiss: reload) {
                JoinTripView(prefilledCode: nil)
            }
        }
        .task {
            if model == nil {
                model = TripListViewModel(tripRepository: appEnvironment.services.trips)
            }
            await model?.load()
        }
    }

    func reload() {
        Task { await model?.load() }
    }

    @ViewBuilder
    var content: some View {
        if let model {
            switch model.state {
            case .idle, .loading:
                ProgressView("Fetching your ledgers…")
                    .tint(BBColor.onCobalt)
                    .foregroundStyle(BBColor.onCobalt)
            case .failed(let message):
                ReceiptCard {
                    BBEmptyState(
                        title: "Couldn't load trips",
                        message: message,
                        actionTitle: "Try again",
                        action: reload
                    )
                }
                .padding()
            case .loaded(let trips):
                if trips.isEmpty {
                    ReceiptCard {
                        BBEmptyState(
                            title: "No trips on the books",
                            message: "Start a trip and the raccoon will keep every rupee accounted for.",
                            actionTitle: "Create your first trip",
                            action: { showingCreate = true }
                        )
                    }
                    .padding()
                } else {
                    ScrollView {
                        LazyVStack(spacing: BBLayout.spacingM) {
                            ForEach(trips) { trip in
                                NavigationLink(value: trip.id) {
                                    TripReceiptCell(trip: trip)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding()
                    }
                    .refreshable { await model.load() }
                    .navigationDestination(for: String.self) { tripID in
                        TripDashboardView(tripID: tripID)
                    }
                }
            }
        } else {
            ProgressView().tint(BBColor.onCobalt)
        }
    }
}

/// One trip in the list.
struct TripReceiptCell: View {
    let trip: Trip

    var body: some View {
        ReceiptCard {
            VStack(alignment: .leading, spacing: BBLayout.spacingS) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(trip.name)
                            .font(BBFont.handwrittenLarge)
                            .foregroundStyle(BBColor.inkBlue)
                            .lineLimit(1)
                        if let destination = trip.destination, !destination.isEmpty {
                            Text(destination)
                                .font(BBFont.handwrittenSmall)
                                .foregroundStyle(BBColor.inkFaded)
                        }
                    }
                    Spacer()
                    if trip.isFinalized {
                        StampBadge("finalized", tone: .red)
                    }
                }

                Rectangle().fill(BBColor.paperLine).frame(height: 1)

                HStack {
                    Text(dateRange)
                        .receiptLabelStyle()
                    Spacer()
                    HStack(spacing: -8) {
                        ForEach(trip.activeParticipants.prefix(4)) { participant in
                            InitialsAvatar(initials: participant.initials, size: 26)
                                .overlay(Circle().stroke(BBColor.cream, lineWidth: 2))
                        }
                    }
                    if trip.activeParticipants.count > 4 {
                        Text("+\(trip.activeParticipants.count - 4)")
                            .font(BBFont.caption)
                            .foregroundStyle(BBColor.inkFaded)
                    }
                }
            }
        }
    }

    var dateRange: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "d MMM"
        return "\(formatter.string(from: trip.startDate)) – \(formatter.string(from: trip.endDate))"
    }
}

#Preview {
    let env = AppEnvironment.preview()
    let session = SessionStore(environment: env)
    return TripListView()
        .environment(env)
        .environment(session)
        .environment(DeepLinkRouter())
        .task { await session.signInAsDevelopmentUser() }
}
