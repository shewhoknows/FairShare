import SwiftUI

/// Type in someone's friend code to add them. Validation (checksum and all)
/// happens locally in FriendCodeService before touching the backend.
struct EnterCodeView: View {
    @Environment(AppEnvironment.self) private var appEnvironment
    @Environment(\.dismiss) private var dismiss

    @State private var code = ""
    @State private var validationMessage: String?
    @State private var saveState: SaveState = .idle
    @State private var addedFriend: Friend?

    var body: some View {
        NavigationStack {
            ZStack {
                BBColor.cobalt.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: BBLayout.spacingM) {
                        if let friend = addedFriend {
                            successCard(friend)
                        } else {
                            entryCard
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("Enter a code")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbarBackground(BBColor.cobaltDeep, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(addedFriend == nil ? "Cancel" : "Done") { dismiss() }
                        .tint(BBColor.onCobalt)
                }
            }
        }
    }

    var entryCard: some View {
        ReceiptFormSection("Friend code") {
            VStack(alignment: .leading, spacing: BBLayout.spacingM) {
                HandwrittenTextField("Code", placeholder: "BB-K4TR-9XWM", text: $code)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .onChange(of: code) { _, newValue in
                        validationMessage = liveValidation(newValue)
                    }

                if let validationMessage {
                    Text(validationMessage)
                        .font(BBFont.caption)
                        .foregroundStyle(BBColor.stampRed)
                }
                if let message = saveState.errorMessage {
                    Text(message)
                        .font(BBFont.caption)
                        .foregroundStyle(BBColor.stampRed)
                }

                Button {
                    Task { await add() }
                } label: {
                    if saveState.isSaving {
                        ProgressView().tint(BBColor.onCobalt)
                    } else {
                        Label("Add friend", systemImage: "person.badge.plus")
                    }
                }
                .buttonStyle(.bbPrimary)
                .disabled(!FriendCodeService.isValid(code, kind: .friend) || saveState.isSaving)

                Text("Trip codes (TR-…) go in Trips → Join a trip instead.")
                    .font(BBFont.caption)
                    .foregroundStyle(BBColor.inkFaded)
            }
        }
    }

    func successCard(_ friend: Friend) -> some View {
        ReceiptCard {
            VStack(spacing: BBLayout.spacingM) {
                StampBadge("added", tone: .green)
                    .scaleEffect(1.3)
                FriendRow(friend: friend)
                Button("Done") { dismiss() }
                    .buttonStyle(.bbPrimary)
            }
            .frame(maxWidth: .infinity)
        }
    }

    /// Gentle live feedback: only complain once enough characters are typed.
    func liveValidation(_ text: String) -> String? {
        let compact = text.filter { $0.isLetter || $0.isNumber }
        guard compact.count >= 10 else { return nil }
        if case .failure(let error) = FriendCodeService.parse(text) {
            return error.userMessage
        }
        return nil
    }

    func add() async {
        saveState = .saving
        do {
            addedFriend = try await appEnvironment.services.friends.addFriend(byCode: code)
            saveState = .saved
        } catch let error as BackendError {
            saveState = .failed(error.userMessage)
        } catch {
            saveState = .failed("Couldn't add them. Try again.")
        }
    }
}

#Preview {
    EnterCodeView()
        .environment(AppEnvironment.preview())
}
