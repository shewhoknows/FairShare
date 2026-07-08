import SwiftUI

/// Scan a friend/trip QR code.
///
/// Camera scanning sits behind `FeatureFlags.cameraScanning`, which is OFF
/// for the first build: the screen, flow, and code-handling are real, but
/// frames come from a mock scanner. Flipping the flag and dropping in a
/// DataScannerViewController (VisionKit) implementation of `CodeScanning`
/// is the documented follow-up — no view changes needed.
enum FeatureFlags {
    static let cameraScanning = false
}

/// Abstraction the view talks to; a VisionKit implementation replaces the
/// mock when camera scanning ships.
protocol CodeScanning {
    func startScanning() async -> String?
}

/// Development stand-in: "scans" the seeded user Priya's friend code after a
/// short delay, so the whole add-by-scan flow can be exercised.
struct MockCodeScanner: CodeScanning {
    func startScanning() async -> String? {
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        return SeedData.make().friends.first?.friendCode
    }
}

struct ScanCodeView: View {
    @Environment(AppEnvironment.self) private var appEnvironment
    @Environment(\.dismiss) private var dismiss

    @State private var scanning = false
    @State private var statusMessage: String?
    @State private var addedFriend: Friend?
    @State private var joinedTrip: Trip?

    private let scanner: CodeScanning = MockCodeScanner()

    var body: some View {
        NavigationStack {
            ZStack {
                BBColor.cobalt.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: BBLayout.spacingM) {
                        if let friend = addedFriend {
                            resultCard(title: "added", content: AnyView(FriendRow(friend: friend)))
                        } else if let trip = joinedTrip {
                            resultCard(title: "you're in", content: AnyView(
                                Text(trip.name)
                                    .font(BBFont.handwrittenLarge)
                                    .foregroundStyle(BBColor.inkBlue)
                            ))
                        } else {
                            scannerCard
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("Scan a code")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbarBackground(BBColor.cobaltDeep, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }.tint(BBColor.onCobalt)
                }
            }
        }
    }

    var scannerCard: some View {
        ReceiptCard {
            VStack(spacing: BBLayout.spacingM) {
                ZStack {
                    RoundedRectangle(cornerRadius: BBLayout.radiusReceipt)
                        .fill(BBColor.ink.opacity(0.85))
                        .frame(height: 240)
                    if scanning {
                        ProgressView("Looking for a code…")
                            .tint(BBColor.onCobalt)
                            .foregroundStyle(BBColor.onCobalt)
                    } else {
                        VStack(spacing: 8) {
                            Image(systemName: "qrcode.viewfinder")
                                .font(.system(size: 54))
                                .foregroundStyle(BBColor.onCobaltFaded)
                            Text(FeatureFlags.cameraScanning
                                 ? "Point at a BillBandit code"
                                 : "Camera scanning arrives in a later build")
                                .font(BBFont.caption)
                                .foregroundStyle(BBColor.onCobaltFaded)
                        }
                    }
                }

                if !FeatureFlags.cameraScanning {
                    StampBadge("dev preview", tone: .gold, angled: false)
                    Text("This build simulates a scan so the flow can be tested end to end.")
                        .font(BBFont.caption)
                        .foregroundStyle(BBColor.inkFaded)
                        .multilineTextAlignment(.center)
                }

                if let statusMessage {
                    Text(statusMessage)
                        .font(BBFont.caption)
                        .foregroundStyle(BBColor.stampRed)
                        .multilineTextAlignment(.center)
                }

                Button {
                    Task { await scan() }
                } label: {
                    Label(FeatureFlags.cameraScanning ? "Start scanning" : "Simulate a scan", systemImage: "viewfinder")
                }
                .buttonStyle(.bbPrimary)
                .disabled(scanning)
            }
            .frame(maxWidth: .infinity)
        }
    }

    func resultCard(title: String, content: AnyView) -> some View {
        ReceiptCard {
            VStack(spacing: BBLayout.spacingM) {
                StampBadge(title, tone: .green)
                    .scaleEffect(1.3)
                content
                Button("Done") { dismiss() }
                    .buttonStyle(.bbPrimary)
            }
            .frame(maxWidth: .infinity)
        }
    }

    func scan() async {
        scanning = true
        statusMessage = nil
        defer { scanning = false }

        guard let raw = await scanner.startScanning() else {
            statusMessage = "Didn't catch a code. Try again."
            return
        }

        // A scanned payload can be a friend code, a trip code, or an invite link.
        if case .success(let parsed) = FriendCodeService.parse(raw) {
            switch parsed.kind {
            case .friend:
                await addFriend(code: parsed.code)
            case .tripInvite:
                await joinTrip(code: parsed.code)
            }
            return
        }
        if case .success(let tripCode) = InviteLinkService.resolve(pastedText: raw) {
            await joinTrip(code: tripCode)
            return
        }
        statusMessage = "That QR code isn't a BillBandit code."
    }

    func addFriend(code: String) async {
        do {
            addedFriend = try await appEnvironment.services.friends.addFriend(byCode: code)
        } catch let error as BackendError {
            statusMessage = error.userMessage
        } catch {
            statusMessage = "Couldn't add them. Try again."
        }
    }

    func joinTrip(code: String) async {
        do {
            joinedTrip = try await appEnvironment.services.invites.joinTrip(inviteCode: code)
        } catch let error as BackendError {
            statusMessage = error.userMessage
        } catch {
            statusMessage = "Couldn't join that trip. Try again."
        }
    }
}

#Preview {
    ScanCodeView()
        .environment(AppEnvironment.preview())
}
