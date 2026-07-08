import SwiftUI
#if canImport(UIKit)
import UIKit
import CoreImage.CIFilterBuiltins
#endif

/// Generates a QR image for a code/link using Core Image. Pure Apple APIs.
public enum QRCodeGenerator {
    #if canImport(UIKit)
    public static func image(for string: String, scale: CGFloat = 12) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(string.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let transformed = output.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        let context = CIContext()
        guard let cgImage = context.createCGImage(transformed, from: transformed.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
    #endif
}

/// A stamped receipt-style QR card: the code as a scannable square, the
/// human-readable code below, copy + share actions.
public struct QRCodeCard: View {
    let title: String
    let code: String
    /// What the QR encodes (a link for trips, the bare code for friends).
    let encodedString: String
    let shareText: String

    @State private var copied = false

    public init(title: String, code: String, encodedString: String, shareText: String) {
        self.title = title
        self.code = code
        self.encodedString = encodedString
        self.shareText = shareText
    }

    public var body: some View {
        ReceiptCard {
            VStack(spacing: BBLayout.spacingM) {
                Text(title)
                    .receiptLabelStyle()

                qrImage
                    .frame(width: 190, height: 190)
                    .padding(10)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: BBLayout.radiusReceipt))
                    .overlay(
                        RoundedRectangle(cornerRadius: BBLayout.radiusReceipt)
                            .strokeBorder(BBColor.paperLine, lineWidth: 1)
                    )
                    .accessibilityLabel(Text("QR code for \(code)"))

                Text(code)
                    .font(BBFont.receiptHeader)
                    .kerning(2)
                    .foregroundStyle(BBColor.ink)
                    .textSelection(.enabled)

                HStack(spacing: BBLayout.spacingM) {
                    Button {
                        copyToPasteboard()
                    } label: {
                        Label(copied ? "Copied!" : "Copy code", systemImage: copied ? "checkmark" : "doc.on.doc")
                    }
                    .buttonStyle(.bbSecondary)

                    ShareLink(item: shareText) {
                        Label("Share", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(.bbPrimary)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder
    var qrImage: some View {
        #if canImport(UIKit)
        if let image = QRCodeGenerator.image(for: encodedString) {
            Image(uiImage: image)
                .interpolation(.none)
                .resizable()
                .scaledToFit()
        } else {
            qrFallback
        }
        #else
        qrFallback
        #endif
    }

    var qrFallback: some View {
        ZStack {
            BBColor.creamDeep
            Image(systemName: "qrcode")
                .font(.system(size: 80))
                .foregroundStyle(BBColor.inkFaded)
        }
    }

    func copyToPasteboard() {
        #if canImport(UIKit)
        UIPasteboard.general.string = code
        #endif
        withAnimation { copied = true }
        Task {
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            withAnimation { copied = false }
        }
    }
}

#Preview("QR card") {
    ZStack {
        BBColor.cobalt.ignoresSafeArea()
        QRCodeCard(
            title: "My friend code",
            code: "BB-K4TR-9XWM",
            encodedString: "BB-K4TR-9XWM",
            shareText: "Add me on BillBandit: BB-K4TR-9XWM"
        )
        .padding()
    }
}
