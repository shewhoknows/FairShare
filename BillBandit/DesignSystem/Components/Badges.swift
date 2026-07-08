import SwiftUI

/// Rubber-stamp label — angled typewriter text in a rough box. Used for
/// trip status ("FINALIZED"), membership states, and the final bill seal.
public struct StampBadge: View {
    public enum Tone { case red, green, gold, cobalt, faded }

    let text: String
    let tone: Tone
    var angled: Bool

    public init(_ text: String, tone: Tone = .red, angled: Bool = true) {
        self.text = text
        self.tone = tone
        self.angled = angled
    }

    var color: Color {
        switch tone {
        case .red: return BBColor.stampRed
        case .green: return BBColor.ledgerGreen
        case .gold: return BBColor.sealGold
        case .cobalt: return BBColor.cobalt
        case .faded: return BBColor.inkFaded
        }
    }

    public var body: some View {
        Text(text.uppercased())
            .font(BBFont.stamp)
            .kerning(1.5)
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .overlay(
                RoundedRectangle(cornerRadius: 3)
                    .strokeBorder(color.opacity(0.85), lineWidth: 1.5)
            )
            .rotationEffect(.degrees(angled ? -4 : 0))
            .opacity(0.92)
            .accessibilityLabel(Text(text))
    }
}

/// Small inline badge for participant membership states.
public struct MembershipBadge: View {
    let participant: TripParticipant

    public init(participant: TripParticipant) {
        self.participant = participant
    }

    public var body: some View {
        switch (participant.kind, participant.membership) {
        case (_, .removed):
            StampBadge("left trip", tone: .faded, angled: false)
        case (.guest, _):
            StampBadge("guest", tone: .gold, angled: false)
        case (_, .pending), (.invited, _):
            StampBadge("invited", tone: .cobalt, angled: false)
        default:
            EmptyView()
        }
    }
}

/// Round initials avatar used everywhere a person shows up.
public struct InitialsAvatar: View {
    let initials: String
    var size: CGFloat = 36
    var tone: Color = BBColor.cobalt

    public init(initials: String, size: CGFloat = 36, tone: Color = BBColor.cobalt) {
        self.initials = initials
        self.size = size
        self.tone = tone
    }

    public var body: some View {
        Text(initials)
            .font(.system(size: size * 0.38, weight: .bold, design: .rounded))
            .foregroundStyle(BBColor.onCobalt)
            .frame(width: size, height: size)
            .background(Circle().fill(tone))
    }
}

/// A selectable person chip for split pickers and participant lists.
public struct ParticipantChip: View {
    let participant: TripParticipant
    var isSelected: Bool
    var action: (() -> Void)?

    public init(participant: TripParticipant, isSelected: Bool = false, action: (() -> Void)? = nil) {
        self.participant = participant
        self.isSelected = isSelected
        self.action = action
    }

    public var body: some View {
        let label = HStack(spacing: 6) {
            InitialsAvatar(initials: participant.initials, size: 22, tone: isSelected ? BBColor.cobalt : BBColor.inkFaded)
            Text(participant.displayName)
                .font(BBFont.caption.weight(.medium))
                .foregroundStyle(BBColor.ink)
                .lineLimit(1)
            MembershipBadge(participant: participant)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: BBLayout.radiusChip, style: .continuous)
                .fill(isSelected ? BBColor.cobalt.opacity(0.14) : BBColor.creamDeep.opacity(0.6))
        )
        .overlay(
            RoundedRectangle(cornerRadius: BBLayout.radiusChip, style: .continuous)
                .strokeBorder(isSelected ? BBColor.cobalt : BBColor.paperLine, lineWidth: isSelected ? 1.5 : 1)
        )

        if let action {
            Button(action: action) { label }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
        } else {
            label
        }
    }
}

#Preview("Badges") {
    ZStack {
        BBColor.cobalt.ignoresSafeArea()
        ReceiptCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    StampBadge("finalized", tone: .red)
                    StampBadge("all square", tone: .green)
                    StampBadge("guest", tone: .gold, angled: false)
                }
                ParticipantChip(
                    participant: .guest(named: "Tempo Driver Anna"),
                    isSelected: true
                )
                ParticipantChip(
                    participant: TripParticipant(kind: .invited, displayName: "Nikhil", membership: .pending)
                )
            }
        }
        .padding()
    }
}
