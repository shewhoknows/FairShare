import Foundation

/// Renders a trip into shareable plain text — the "final bill" that goes into
/// the group chat. Pure text so it works everywhere; a PDF renderer can be
/// added later behind the same interface.
public enum TripSummaryComposer {

    public static func summaryText(trip: Trip, summary: TripLedgerSummary) -> String {
        var lines: [String] = []
        let rule = String(repeating: "—", count: 26)

        lines.append("🦝 \(trip.name.uppercased())")
        if let destination = trip.destination, !destination.isEmpty {
            lines.append("📍 \(destination)")
        }
        lines.append(dateRange(trip: trip))
        lines.append(rule)

        let total = Money(minorUnits: summary.totalSpend, currency: summary.currency)
        lines.append("Total spend: \(total.formatted)")
        lines.append("")
        lines.append("WHO PAID WHAT")

        for balance in summary.balances where balance.paid > 0 || balance.owes > 0 {
            let name = trip.displayName(forParticipantID: balance.participantID)
            let paid = Money(minorUnits: balance.paid, currency: summary.currency)
            let net = Money(minorUnits: balance.net, currency: summary.currency)
            lines.append("• \(name): paid \(paid.formatted) (net \(net.signedFormatted))")
        }

        lines.append("")
        if summary.settlements.isEmpty {
            lines.append("All square. Nobody owes anybody. ✅")
        } else {
            lines.append("TO SETTLE UP")
            for instruction in summary.settlements {
                let from = trip.displayName(forParticipantID: instruction.fromParticipantID)
                let to = trip.displayName(forParticipantID: instruction.toParticipantID)
                let amount = Money(minorUnits: instruction.amountMinorUnits, currency: summary.currency)
                lines.append("→ \(from) pays \(to) \(amount.formatted)")
            }
        }

        lines.append(rule)
        lines.append("Tallied by BillBandit — the trip ledger that keeps everyone honest.")
        return lines.joined(separator: "\n")
    }

    public static func inviteText(trip: Trip, link: TripInviteLink) -> String {
        """
        You're invited to split expenses for "\(trip.name)" on BillBandit. 🦝

        Join the trip here:
        \(link.webURL.absoluteString)

        Or enter this trip code in the app:
        \(link.tripInviteCode)
        """
    }

    public static func friendCodeText(profile: UserProfile) -> String {
        """
        Add me on BillBandit — my friend code is:

        \(profile.friendCode)

        Enter it under Friends → Enter a code, and we can split trips together. 🦝
        """
    }

    static func dateRange(trip: Trip) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        let start = formatter.string(from: trip.startDate)
        let end = formatter.string(from: trip.endDate)
        return start == end ? "🗓 \(start)" : "🗓 \(start) – \(end)"
    }
}
