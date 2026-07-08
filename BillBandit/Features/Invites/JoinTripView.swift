import SwiftUI

/// Join a trip from a pasted invite link, an opened deep link, or a typed
/// trip code.
struct JoinTripView: View {
    /// Code arriving from a deep link, already validated by the resolver.
    let prefilledCode: String?

    @Environment(AppEnvironment.self) private var appEnvironment
    @Environment(\.dismiss) private var dismiss

    @State private var input = ""
    @State private var resolveError: String?
    @State private var joinState: SaveState = .idle
    @State private var joinedTrip: Trip?

    var body: some View {
        NavigationStack {
            ZStack {
                BBColor.cobalt.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: BBLayout.spacingM) {
                        if let trip = joinedTrip {
                            joinedCard(trip)
                        } else {
                            entryCard
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("Join a trip")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbarBackground(BBColor.cobaltDeep, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(joinedTrip == nil ? "Cancel" : "Done") { dismiss() }
                        .tint(BBColor.onCobalt)
                }
            }
            .onAppear {
                if let code = prefilledCode {
                    input = code
                    Task { await join() }
                }
            }
        }
    }

    var entryCard: some View {
        ReceiptFormSection("Paste an invite link or trip code") {
            VStack(alignment: .leading, spacing: BBLayout.spacingM) {
                HandwrittenTextField(
                    "Invite",
                    placeholder: "https://billbandit.app/join/TR-…",
                    text: $input
                )
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)

                if let resolveError {
                    Text(resolveError)
                        .font(BBFont.caption)
                        .foregroundStyle(BBColor.stampRed)
                }
                if let message = joinState.errorMessage {
                    Text(message)
                        .font(BBFont.caption)
                        .foregroundStyle(BBColor.stampRed)
                }

                Button {
                    Task { await join() }
                } label: {
                    if joinState.isSaving {
                        ProgressView().tint(BBColor.onCobalt)
                    } else {
                        Label("Join trip", systemImage: "figure.wave")
                    }
                }
                .buttonStyle(.bbPrimary)
                .disabled(input.trimmingCharacters(in: .whitespaces).isEmpty || joinState.isSaving)

                Text("Links look like billbandit.app/join/TR-7GKX-Q2NM. A bare code works too.")
                    .font(BBFont.caption)
                    .foregroundStyle(BBColor.inkFaded)
            }
        }
    }

    func joinedCard(_ trip: Trip) -> some View {
        ReceiptCard {
            VStack(spacing: BBLayout.spacingM) {
                StampBadge("you're in", tone: .green)
                    .scaleEffect(1.3)
                Text(trip.name)
                    .font(BBFont.handwrittenLarge)
                    .foregroundStyle(BBColor.inkBlue)
                if let destination = trip.destination, !destination.isEmpty {
                    Text(destination)
                        .font(BBFont.handwrittenSmall)
                        .foregroundStyle(BBColor.inkFaded)
                }
                Text("You're on the trip. It'll show up in your trips list.")
                    .font(BBFont.body)
                    .foregroundStyle(BBColor.inkFaded)
                    .multilineTextAlignment(.center)
                Button("Take me to my trips") { dismiss() }
                    .buttonStyle(.bbPrimary)
            }
            .frame(maxWidth: .infinity)
        }
    }

    func join() async {
        resolveError = nil
        let code: String
        switch InviteLinkService.resolve(pastedText: input) {
        case .success(let resolved):
            code = resolved
        case .failure(let error):
            resolveError = error.userMessage
            return
        }

        joinState = .saving
        do {
            joinedTrip = try await appEnvironment.services.invites.joinTrip(inviteCode: code)
            joinState = .saved
        } catch let error as BackendError {
            joinState = .failed(error.userMessage)
        } catch {
            joinState = .failed("Couldn't join the trip. Check the link and try again.")
        }
    }
}

#Preview {
    JoinTripView(prefilledCode: nil)
        .environment(AppEnvironment.preview())
}
