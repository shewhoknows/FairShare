import SwiftUI

/// Filled call-to-action. Cream label on cobalt when placed on paper;
/// use `.inverted` on cobalt backgrounds.
public struct BBPrimaryButtonStyle: ButtonStyle {
    public enum Palette { case standard, inverted, destructive }
    var palette: Palette = .standard

    public init(palette: Palette = .standard) {
        self.palette = palette
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(BBFont.cardTitle)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(background)
            .foregroundStyle(foreground)
            .clipShape(RoundedRectangle(cornerRadius: BBLayout.radiusButton, style: .continuous))
            .opacity(configuration.isPressed ? 0.82 : 1)
            .scaleEffect(configuration.isPressed ? 0.99 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }

    var background: Color {
        switch palette {
        case .standard: return BBColor.cobalt
        case .inverted: return BBColor.cream
        case .destructive: return BBColor.stampRed
        }
    }

    var foreground: Color {
        switch palette {
        case .standard, .destructive: return BBColor.onCobalt
        case .inverted: return BBColor.cobaltDeep
        }
    }
}

/// Quiet outlined companion button.
public struct BBSecondaryButtonStyle: ButtonStyle {
    public enum Palette { case onPaper, onCobalt }
    var palette: Palette = .onPaper

    public init(palette: Palette = .onPaper) {
        self.palette = palette
    }

    public func makeBody(configuration: Configuration) -> some View {
        let tint: Color = palette == .onPaper ? BBColor.cobalt : BBColor.onCobalt
        return configuration.label
            .font(BBFont.cardTitle)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(
                RoundedRectangle(cornerRadius: BBLayout.radiusButton, style: .continuous)
                    .strokeBorder(tint.opacity(0.55), lineWidth: 1.5)
            )
            .foregroundStyle(tint)
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

public extension ButtonStyle where Self == BBPrimaryButtonStyle {
    static var bbPrimary: BBPrimaryButtonStyle { BBPrimaryButtonStyle() }
    static var bbPrimaryInverted: BBPrimaryButtonStyle { BBPrimaryButtonStyle(palette: .inverted) }
    static var bbDestructive: BBPrimaryButtonStyle { BBPrimaryButtonStyle(palette: .destructive) }
}

public extension ButtonStyle where Self == BBSecondaryButtonStyle {
    static var bbSecondary: BBSecondaryButtonStyle { BBSecondaryButtonStyle() }
    static var bbSecondaryOnCobalt: BBSecondaryButtonStyle { BBSecondaryButtonStyle(palette: .onCobalt) }
}

#Preview("Buttons") {
    ZStack {
        BBColor.cobalt.ignoresSafeArea()
        VStack(spacing: 14) {
            Button("Add expense") {}.buttonStyle(.bbPrimaryInverted)
            Button("Share invite link") {}.buttonStyle(.bbSecondaryOnCobalt)
            ReceiptCard(showsPerforation: false) {
                VStack(spacing: 12) {
                    Button("Finalize trip") {}.buttonStyle(.bbPrimary)
                    Button("Not yet") {}.buttonStyle(.bbSecondary)
                    Button("Delete trip") {}.buttonStyle(.bbDestructive)
                }
            }
        }
        .padding()
    }
}
