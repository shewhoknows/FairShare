import SwiftUI

/// Compact card showing a trip invite link with share/copy affordances.
public struct InviteLinkCard: View {
    let link: TripInviteLink
    let shareText: String

    @State private var copied = false

    public init(link: TripInviteLink, shareText: String) {
        self.link = link
        self.shareText = shareText
    }

    public var body: some View {
        ReceiptCard(showsPerforation: false) {
            VStack(alignment: .leading, spacing: BBLayout.spacingS) {
                Text("Trip invite link")
                    .receiptLabelStyle()
                Text(link.webURL.absoluteString)
                    .font(BBFont.caption.monospaced())
                    .foregroundStyle(BBColor.cobaltDeep)
                    .lineLimit(2)
                    .textSelection(.enabled)
                HStack(spacing: BBLayout.spacingM) {
                    Button {
                        copyLink()
                    } label: {
                        Label(copied ? "Copied!" : "Copy link", systemImage: copied ? "checkmark" : "link")
                    }
                    .buttonStyle(.bbSecondary)

                    ShareLink(item: shareText) {
                        Label("Share", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(.bbPrimary)
                }
            }
        }
    }

    func copyLink() {
        #if canImport(UIKit)
        UIPasteboard.general.string = link.webURL.absoluteString
        #endif
        withAnimation { copied = true }
        Task {
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            withAnimation { copied = false }
        }
    }
}

/// The user's own friend code, receipt-stamp style, for the Friends screen.
public struct FriendCodeCard: View {
    let profile: UserProfile
    var onShowQR: (() -> Void)?

    public init(profile: UserProfile, onShowQR: (() -> Void)? = nil) {
        self.profile = profile
        self.onShowQR = onShowQR
    }

    public var body: some View {
        ReceiptCard(showsPerforation: false) {
            HStack(spacing: BBLayout.spacingM) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Your friend code")
                        .receiptLabelStyle()
                    Text(profile.friendCode)
                        .font(BBFont.receiptHeader)
                        .kerning(1.5)
                        .foregroundStyle(BBColor.ink)
                        .textSelection(.enabled)
                }
                Spacer()
                if let onShowQR {
                    Button(action: onShowQR) {
                        Image(systemName: "qrcode")
                            .font(.title2)
                            .foregroundStyle(BBColor.cobalt)
                            .frame(width: 44, height: 44)
                            .background(
                                RoundedRectangle(cornerRadius: BBLayout.radiusChip)
                                    .fill(BBColor.creamDeep.opacity(0.7))
                            )
                    }
                    .accessibilityLabel(Text("Show QR code"))
                }
            }
        }
    }
}

#Preview("Code cards") {
    ZStack {
        BBColor.cobalt.ignoresSafeArea()
        VStack(spacing: 16) {
            FriendCodeCard(profile: SeedData.currentUser, onShowQR: {})
            if let link = InviteLinkService.link(forTripInviteCode: SeedData.make().trips[0].inviteCode) {
                InviteLinkCard(link: link, shareText: "Join my trip!")
            }
        }
        .padding()
    }
}
