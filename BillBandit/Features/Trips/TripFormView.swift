import SwiftUI

/// Create/edit a trip. New-entry fields use the handwritten treatment; the
/// structural controls (dates, currency) stay in the primary voice.
struct TripFormView: View {
    enum Mode {
        case create
        case edit(Trip)
    }

    let mode: Mode
    /// Participant ids referenced by existing expenses — these can be marked
    /// "removed" but never deleted, so history keeps computing.
    var lockedParticipantIDs: Set<String> = []
    var onSaved: ((Trip) -> Void)? = nil

    @Environment(AppEnvironment.self) private var appEnvironment
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var destination = ""
    @State private var startDate = Date()
    @State private var endDate = Date()
    @State private var currency: Currency = .inr
    @State private var participants: [TripParticipant] = []
    @State private var saveState: SaveState = .idle
    @State private var problems: [String] = []
    @State private var showingPeoplePicker = false

    var body: some View {
        NavigationStack {
            ZStack {
                BBColor.cobalt.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: BBLayout.spacingM) {
                        ReceiptFormSection("The trip") {
                            VStack(spacing: BBLayout.spacingM) {
                                HandwrittenTextField("Trip name", placeholder: "Goa, again", text: $name, large: true)
                                HandwrittenTextField("Destination (optional)", placeholder: "Anjuna, Goa", text: $destination)
                            }
                        }

                        ReceiptFormSection("Dates") {
                            VStack(spacing: BBLayout.spacingS) {
                                DatePicker("Starts", selection: $startDate, displayedComponents: .date)
                                DatePicker("Ends", selection: $endDate, in: startDate..., displayedComponents: .date)
                            }
                            .font(BBFont.body)
                            .tint(BBColor.cobalt)
                        }

                        ReceiptFormSection("Currency") {
                            Picker("Currency", selection: $currency) {
                                ForEach(Currency.allCases, id: \.self) { currency in
                                    Text("\(currency.symbol) \(currency.rawValue)").tag(currency)
                                }
                            }
                            .pickerStyle(.menu)
                            .tint(BBColor.cobalt)
                            if isEditing {
                                Text("Changing currency does not convert existing expenses.")
                                    .font(BBFont.caption)
                                    .foregroundStyle(BBColor.inkFaded)
                            }
                        }

                        ReceiptFormSection("People on this trip") {
                            VStack(alignment: .leading, spacing: BBLayout.spacingS) {
                                FlowingChips(participants: participants)
                                Button {
                                    showingPeoplePicker = true
                                } label: {
                                    Label("Add or manage people", systemImage: "person.badge.plus")
                                }
                                .buttonStyle(.bbSecondary)
                            }
                        }

                        ForEach(problems, id: \.self) { problem in
                            errorLine(problem)
                        }
                        if let message = saveState.errorMessage {
                            errorLine(message)
                        }

                        Button {
                            Task { await save() }
                        } label: {
                            if saveState.isSaving {
                                ProgressView().tint(BBColor.onCobalt)
                            } else {
                                Text(isEditing ? "Save changes" : "Create trip")
                            }
                        }
                        .buttonStyle(.bbPrimaryInverted)
                        .disabled(saveState.isSaving)
                    }
                    .padding()
                }
            }
            .navigationTitle(isEditing ? "Edit trip" : "New trip")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbarBackground(BBColor.cobaltDeep, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.tint(BBColor.onCobalt)
                }
            }
            .sheet(isPresented: $showingPeoplePicker) {
                AddParticipantsView(
                    participants: $participants,
                    lockedParticipantIDs: lockedParticipantIDs
                )
            }
            .onAppear(perform: populate)
        }
    }

    var isEditing: Bool {
        if case .edit = mode { return true }
        return false
    }

    func errorLine(_ message: String) -> some View {
        Text(message)
            .font(BBFont.caption)
            .foregroundStyle(BBColor.onCobalt)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(BBColor.stampRed.opacity(0.85))
            .clipShape(RoundedRectangle(cornerRadius: BBLayout.radiusChip))
    }

    func populate() {
        switch mode {
        case .create:
            if participants.isEmpty, let profile = session.currentProfile {
                participants = [.currentUser(profile)]
            }
        case .edit(let trip):
            guard name.isEmpty else { return }
            name = trip.name
            destination = trip.destination ?? ""
            startDate = trip.startDate
            endDate = trip.endDate
            currency = trip.currency
            participants = trip.participants
        }
    }

    func save() async {
        problems = TripValidator.validate(name: name, startDate: startDate, endDate: endDate)
        guard problems.isEmpty else { return }
        guard let profile = session.currentProfile else {
            saveState = .failed(BackendError.notSignedIn.userMessage)
            return
        }

        saveState = .saving
        let trimmedDestination = destination.trimmingCharacters(in: .whitespaces)
        do {
            let saved: Trip
            switch mode {
            case .create:
                let trip = Trip(
                    name: name.trimmingCharacters(in: .whitespaces),
                    destination: trimmedDestination.isEmpty ? nil : trimmedDestination,
                    startDate: startDate,
                    endDate: endDate,
                    currency: currency,
                    participants: participants,
                    ownerProfileID: profile.id,
                    inviteCode: FriendCodeService.generate(kind: .tripInvite)
                )
                saved = try await appEnvironment.services.trips.create(trip)
            case .edit(var trip):
                trip.name = name.trimmingCharacters(in: .whitespaces)
                trip.destination = trimmedDestination.isEmpty ? nil : trimmedDestination
                trip.startDate = startDate
                trip.endDate = endDate
                trip.currency = currency
                trip.participants = participants
                saved = try await appEnvironment.services.trips.update(trip)
            }
            saveState = .saved
            onSaved?(saved)
            dismiss()
        } catch let error as BackendError {
            saveState = .failed(error.userMessage)
        } catch {
            saveState = .failed("Couldn't save the trip. Check your connection and try again.")
        }
    }
}

/// Simple wrapping chip layout (rows of chips that wrap by count).
struct FlowingChips: View {
    let participants: [TripParticipant]

    var body: some View {
        if participants.isEmpty {
            Text("Just you so far.")
                .font(BBFont.handwrittenSmall)
                .foregroundStyle(BBColor.inkFaded)
        } else {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), alignment: .leading)], alignment: .leading, spacing: 8) {
                ForEach(participants.filter(\.isCountable)) { participant in
                    ParticipantChip(participant: participant)
                }
            }
        }
    }
}

#Preview("Create") {
    let env = AppEnvironment.preview()
    let session = SessionStore(environment: env)
    return TripFormView(mode: .create)
        .environment(env)
        .environment(session)
        .task { await session.signInAsDevelopmentUser() }
}
