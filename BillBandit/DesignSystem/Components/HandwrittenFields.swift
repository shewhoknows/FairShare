import SwiftUI

/// Text field for user-entered content — trip names, expense titles,
/// nicknames. Renders in the handwritten voice in ballpoint blue, sitting
/// on a ruled line, so new entries feel written onto the receipt.
public struct HandwrittenTextField: View {
    let label: String
    let placeholder: String
    @Binding var text: String
    var large: Bool

    public init(_ label: String, placeholder: String, text: Binding<String>, large: Bool = false) {
        self.label = label
        self.placeholder = placeholder
        self._text = text
        self.large = large
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: BBLayout.spacingXS) {
            Text(label)
                .receiptLabelStyle()
            TextField(placeholder, text: $text, axis: .horizontal)
                .font(large ? BBFont.handwrittenLarge : BBFont.handwritten)
                .foregroundStyle(BBColor.inkBlue)
                .tint(BBColor.cobalt)
                .padding(.bottom, 4)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(BBColor.paperLine)
                        .frame(height: 1)
                }
                .accessibilityLabel(Text(label))
        }
    }
}

/// Multi-line handwritten editor for notes.
public struct HandwrittenTextEditor: View {
    let label: String
    let placeholder: String
    @Binding var text: String

    public init(_ label: String, placeholder: String, text: Binding<String>) {
        self.label = label
        self.placeholder = placeholder
        self._text = text
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: BBLayout.spacingXS) {
            Text(label)
                .receiptLabelStyle()
            ZStack(alignment: .topLeading) {
                if text.isEmpty {
                    Text(placeholder)
                        .font(BBFont.handwrittenSmall)
                        .foregroundStyle(BBColor.inkFaded.opacity(0.6))
                        .padding(.top, 8)
                        .padding(.leading, 5)
                }
                TextEditor(text: $text)
                    .font(BBFont.handwrittenSmall)
                    .foregroundStyle(BBColor.inkBlue)
                    .tint(BBColor.cobalt)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 72)
            }
            .background(
                // Ruled paper lines behind the notes.
                VStack(spacing: 24) {
                    ForEach(0..<3, id: \.self) { _ in
                        Rectangle().fill(BBColor.paperLine.opacity(0.6)).frame(height: 1)
                    }
                }
                .padding(.top, 30),
                alignment: .top
            )
            .accessibilityLabel(Text(label))
        }
    }
}

#Preview("Handwritten fields") {
    struct Demo: View {
        @State var name = "Goa, Again"
        @State var empty = ""
        @State var notes = ""
        var body: some View {
            ZStack {
                BBColor.cobalt.ignoresSafeArea()
                ReceiptCard {
                    VStack(spacing: 18) {
                        HandwrittenTextField("Trip name", placeholder: "Where to?", text: $name, large: true)
                        HandwrittenTextField("Destination", placeholder: "Anjuna, Goa", text: $empty)
                        HandwrittenTextEditor("Notes", placeholder: "Anything worth remembering…", text: $notes)
                    }
                }
                .padding()
            }
        }
    }
    return Demo()
}
