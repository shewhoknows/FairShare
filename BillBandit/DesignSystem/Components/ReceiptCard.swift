import SwiftUI

/// The signature surface: a warm cream card with a perforated receipt edge
/// and a soft paper shadow, sitting on the cobalt table.
public struct ReceiptCard<Content: View>: View {
    let showsPerforation: Bool
    @ViewBuilder let content: () -> Content

    public init(showsPerforation: Bool = true, @ViewBuilder content: @escaping () -> Content) {
        self.showsPerforation = showsPerforation
        self.content = content
    }

    public var body: some View {
        VStack(spacing: 0) {
            if showsPerforation {
                PerforatedEdge()
                    .fill(BBColor.cream)
                    .frame(height: 10)
            }
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(BBLayout.spacingM)
                .background(BBColor.cream)
            if showsPerforation {
                PerforatedEdge(pointingDown: true)
                    .fill(BBColor.cream)
                    .frame(height: 10)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: BBLayout.radiusReceipt, style: .continuous))
        .shadow(
            color: BBLayout.paperShadowColor,
            radius: BBLayout.paperShadowRadius,
            x: 0,
            y: BBLayout.paperShadowY
        )
    }
}

/// Zigzag torn-receipt edge.
struct PerforatedEdge: Shape {
    var pointingDown = false

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let toothWidth: CGFloat = 12
        let teeth = max(1, Int(rect.width / toothWidth))
        let width = rect.width / CGFloat(teeth)

        if pointingDown {
            path.move(to: CGPoint(x: 0, y: 0))
            path.addLine(to: CGPoint(x: rect.width, y: 0))
            for i in stride(from: teeth - 1, through: 0, by: -1) {
                let x0 = CGFloat(i) * width
                path.addLine(to: CGPoint(x: x0 + width, y: 0))
                path.addLine(to: CGPoint(x: x0 + width / 2, y: rect.height))
                path.addLine(to: CGPoint(x: x0, y: 0))
            }
        } else {
            path.move(to: CGPoint(x: 0, y: rect.height))
            for i in 0..<teeth {
                let x0 = CGFloat(i) * width
                path.addLine(to: CGPoint(x: x0 + width / 2, y: 0))
                path.addLine(to: CGPoint(x: x0 + width, y: rect.height))
            }
            path.addLine(to: CGPoint(x: 0, y: rect.height))
        }
        path.closeSubpath()
        return path
    }
}

/// A titled section inside a form, styled like a block on a receipt:
/// typewriter header, ruled divider, cream body.
public struct ReceiptFormSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    public init(_ title: String, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.content = content
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: BBLayout.spacingS) {
            Text(title)
                .receiptLabelStyle()
            Rectangle()
                .fill(BBColor.paperLine)
                .frame(height: 1)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(BBLayout.spacingM)
        .background(BBColor.cream)
        .clipShape(RoundedRectangle(cornerRadius: BBLayout.radiusReceipt, style: .continuous))
        .shadow(color: BBLayout.paperShadowColor.opacity(0.6), radius: 4, x: 0, y: 2)
    }
}

#Preview("Receipt card") {
    ZStack {
        BBColor.cobalt.ignoresSafeArea()
        VStack(spacing: 20) {
            ReceiptCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Goa, Again").font(BBFont.handwrittenLarge).foregroundStyle(BBColor.inkBlue)
                    Text("Trip total").receiptLabelStyle()
                    Text("₹26,537.00").font(BBFont.amountLarge).foregroundStyle(BBColor.ink)
                }
            }
            ReceiptFormSection("Who paid") {
                Text("Priya").font(BBFont.handwritten).foregroundStyle(BBColor.inkBlue)
            }
        }
        .padding()
    }
}
