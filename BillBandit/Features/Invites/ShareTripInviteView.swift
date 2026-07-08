import SwiftUI

/// Share a trip: the invite link card, a QR of the link, and the trip code
/// for people who'd rather type.
struct ShareTripInviteView: View {
    let trip: Trip

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                BBColor.cobalt.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: BBLayout.spacingM) {
                        if let link = InviteLinkService.link(forTripInviteCode: trip.inviteCode) {
                            QRCodeCard(
                                title: "Scan to join \"\(trip.name)\"",
                                code: trip.inviteCode,
                                encodedString: link.webURL.absoluteString,
                                shareText: TripSummaryComposer.inviteText(trip: trip, link: link)
                            )

                            InviteLinkCard(
                                link: link,
                                shareText: TripSummaryComposer.inviteText(trip: trip, link: link)
                            )

                            ReceiptCard(showsPerforation: false) {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("How joining works").receiptLabelStyle()
                                    Text("Anyone with the link or code lands on this trip after signing in. Until then they show up as invited — expenses can include them right away.")
                                        .font(BBFont.caption)
                                        .foregroundStyle(BBColor.inkFaded)
                                }
                            }
                        } else {
                            ReceiptCard {
                                BBEmptyState(
                                    title: "No invite code",
                                    message: "This trip is missing its invite code. Edit and re-save the trip to mint one."
                                )
                            }
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("Invite to trip")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbarBackground(BBColor.cobaltDeep, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.tint(BBColor.onCobalt)
                }
            }
        }
    }
}

#Preview {
    ShareTripInviteView(trip: SeedData.make().trips[0])
}
