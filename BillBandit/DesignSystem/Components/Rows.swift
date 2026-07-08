import SwiftUI

/// Label–amount line on a receipt: dotted leader, monospaced-digit amount.
public struct AmountRow: View {
    let label: String
    let amount: Money
    var emphasized: Bool
    var tint: Color?

    public init(_ label: String, amount: Money, emphasized: Bool = false, tint: Color? = nil) {
        self.label = label
        self.amount = amount
        self.emphasized = emphasized
        self.tint = tint
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(label)
                .font(emphasized ? BBFont.cardTitle : BBFont.body)
                .foregroundStyle(BBColor.ink)
                .lineLimit(1)
            DottedLeader()
            Text(amount.formatted)
                .font(emphasized ? BBFont.amountLarge : BBFont.amount)
                .foregroundStyle(tint ?? BBColor.ink)
        }
        .accessibilityElement(children: .combine)
    }
}

struct DottedLeader: View {
    var body: some View {
        GeometryReader { proxy in
            Path { path in
                path.move(to: CGPoint(x: 0, y: proxy.size.height - 4))
                path.addLine(to: CGPoint(x: proxy.size.width, y: proxy.size.height - 4))
            }
            .stroke(BBColor.paperLine, style: StrokeStyle(lineWidth: 1.5, dash: [1.5, 4]))
        }
        .frame(minWidth: 12)
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
    }
}

/// One friend in a list, with avatar and state badge.
public struct FriendRow: View {
    let friend: Friend

    public init(friend: Friend) {
        self.friend = friend
    }

    public var body: some View {
        HStack(spacing: BBLayout.spacingM) {
            InitialsAvatar(
                initials: friend.initials,
                tone: friend.status == .active ? BBColor.cobalt : BBColor.inkFaded
            )
            VStack(alignment: .leading, spacing: 2) {
                Text(friend.displayName)
                    .font(BBFont.cardTitle)
                    .foregroundStyle(BBColor.ink)
                if let email = friend.email {
                    Text(email)
                        .font(BBFont.caption)
                        .foregroundStyle(BBColor.inkFaded)
                }
            }
            Spacer()
            if friend.status == .invitedPending {
                StampBadge("invited", tone: .cobalt, angled: false)
            } else if friend.status == .inactive {
                StampBadge("removed", tone: .faded, angled: false)
            }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }
}

/// A person's net position on the trip.
public struct BalanceRow: View {
    let name: String
    let balance: ParticipantBalance
    let currency: Currency

    public init(name: String, balance: ParticipantBalance, currency: Currency) {
        self.name = name
        self.balance = balance
        self.currency = currency
    }

    public var body: some View {
        let net = Money(minorUnits: balance.net, currency: currency)
        let paid = Money(minorUnits: balance.paid, currency: currency)
        return HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(BBFont.cardTitle)
                    .foregroundStyle(BBColor.ink)
                Text("paid \(paid.formatted)")
                    .font(BBFont.caption)
                    .foregroundStyle(BBColor.inkFaded)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(net.signedFormatted)
                    .font(BBFont.amount)
                    .foregroundStyle(BBColor.balanceTint(forNet: balance.net))
                Text(balance.net > 0 ? "gets back" : balance.net < 0 ? "owes" : "all square")
                    .receiptLabelStyle()
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

/// "A pays B ₹1,250" instruction row.
public struct SettlementRow: View {
    let fromName: String
    let toName: String
    let amount: Money

    public init(fromName: String, toName: String, amount: Money) {
        self.fromName = fromName
        self.toName = toName
        self.amount = amount
    }

    public var body: some View {
        HStack(spacing: BBLayout.spacingS) {
            Text(fromName)
                .font(BBFont.cardTitle)
                .foregroundStyle(BBColor.ink)
            Image(systemName: "arrow.right")
                .font(.caption.bold())
                .foregroundStyle(BBColor.stampRed)
            Text(toName)
                .font(BBFont.cardTitle)
                .foregroundStyle(BBColor.ink)
            DottedLeader()
            Text(amount.formatted)
                .font(BBFont.amount)
                .foregroundStyle(BBColor.ink)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("\(fromName) pays \(toName) \(amount.formatted)"))
    }
}

#Preview("Rows") {
    ZStack {
        BBColor.cobalt.ignoresSafeArea()
        ReceiptCard {
            VStack(spacing: 10) {
                AmountRow("Beach villa, 3 nights", amount: Money(minorUnits: 18_600_00, currency: .inr))
                AmountRow("Total", amount: Money(minorUnits: 26_537_00, currency: .inr), emphasized: true)
                Divider()
                BalanceRow(
                    name: "Priya",
                    balance: ParticipantBalance(participantID: "p", paid: 345_000, owes: 812_500),
                    currency: .inr
                )
                SettlementRow(fromName: "Arjun", toName: "Priya", amount: Money(minorUnits: 1_250_00, currency: .inr))
                FriendRow(friend: Friend(displayName: "Nikhil Rao", email: "nikhil@example.com", status: .invitedPending))
            }
        }
        .padding()
    }
}
