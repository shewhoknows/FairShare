import SwiftUI

/// On-brand empty state: the raccoon shrugs, a warm line of copy, and an
/// optional call to action.
public struct BBEmptyState: View {
    let title: String
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    public init(title: String, message: String, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        self.title = title
        self.message = message
        self.actionTitle = actionTitle
        self.action = action
    }

    public var body: some View {
        VStack(spacing: BBLayout.spacingM) {
            RaccoonMascot(size: 84)
            Text(title)
                .font(BBFont.receiptHeader)
                .foregroundStyle(BBColor.ink)
                .multilineTextAlignment(.center)
            Text(message)
                .font(BBFont.body)
                .foregroundStyle(BBColor.inkFaded)
                .multilineTextAlignment(.center)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.bbPrimary)
                    .padding(.top, BBLayout.spacingS)
            }
        }
        .padding(BBLayout.spacingL)
        .frame(maxWidth: .infinity)
    }
}

/// The reformed raccoon, drawn in code (no bitmap assets existed to reuse).
/// Kept simple and friendly: round face, bandit mask, honest eyes.
public struct RaccoonMascot: View {
    var size: CGFloat = 96

    public init(size: CGFloat = 96) {
        self.size = size
    }

    public var body: some View {
        ZStack {
            // Ears
            HStack(spacing: size * 0.42) {
                Ear(size: size)
                Ear(size: size)
            }
            .offset(y: -size * 0.38)

            // Head
            Circle()
                .fill(Color(red: 0.55, green: 0.53, blue: 0.50))
                .frame(width: size, height: size)

            // Bandit mask band
            Capsule()
                .fill(BBColor.ink.opacity(0.85))
                .frame(width: size * 0.94, height: size * 0.30)
                .offset(y: -size * 0.05)

            // Eyes
            HStack(spacing: size * 0.24) {
                Eye(size: size)
                Eye(size: size)
            }
            .offset(y: -size * 0.05)

            // Snout
            Ellipse()
                .fill(BBColor.cream)
                .frame(width: size * 0.42, height: size * 0.32)
                .offset(y: size * 0.26)

            // Nose
            Circle()
                .fill(BBColor.ink)
                .frame(width: size * 0.12, height: size * 0.12)
                .offset(y: size * 0.19)
        }
        .frame(width: size * 1.3, height: size * 1.3)
        .accessibilityHidden(true)
    }

    struct Ear: View {
        let size: CGFloat
        var body: some View {
            Circle()
                .fill(Color(red: 0.42, green: 0.40, blue: 0.38))
                .frame(width: size * 0.34, height: size * 0.34)
        }
    }

    struct Eye: View {
        let size: CGFloat
        var body: some View {
            ZStack {
                Circle()
                    .fill(BBColor.cream)
                    .frame(width: size * 0.17, height: size * 0.17)
                Circle()
                    .fill(BBColor.ink)
                    .frame(width: size * 0.08, height: size * 0.08)
            }
        }
    }
}

#Preview("Empty state") {
    ZStack {
        BBColor.cobalt.ignoresSafeArea()
        ReceiptCard {
            BBEmptyState(
                title: "No expenses yet",
                message: "The ledger is spotless. Add the first expense and let the raccoon keep count.",
                actionTitle: "Add expense",
                action: {}
            )
        }
        .padding()
    }
}
