import SwiftUI

/// BillBandit's three typographic voices, all built on fonts that ship with
/// iOS (no bundling or licensing needed):
///
///  * **Primary** — SF Pro (system). Navigation, buttons, totals, summaries,
///    dense rows, anything that must be effortlessly readable.
///  * **Typewriter** — American Typewriter. Receipt metadata: section
///    headers, tags, stamps, short labels. Used selectively.
///  * **Handwritten** — Noteworthy. User-entered content only: trip names
///    being typed, expense titles, notes, nicknames. Warm and personal, and
///    never used for dense tables, totals, buttons, or long paragraphs.
///
/// Every font scales with Dynamic Type via `relativeTo:`.
/// To upgrade to a custom licensed handwriting font later, change
/// `handwrittenFontName` and add the font file + license note (docs/DESIGN.md).
public enum BBFont {

    static let typewriterFontName = "AmericanTypewriter-Semibold"
    static let typewriterBoldFontName = "AmericanTypewriter-Bold"
    static let handwrittenFontName = "Noteworthy-Bold"
    static let handwrittenLightFontName = "Noteworthy-Light"

    // MARK: Primary (SF Pro)

    public static let screenTitle = Font.system(.title2, design: .default).weight(.bold)
    public static let cardTitle = Font.system(.headline, design: .default)
    public static let body = Font.system(.body, design: .default)
    public static let caption = Font.system(.caption, design: .default)
    /// Totals & amounts: monospaced digits so columns of money line up.
    public static let amount = Font.system(.body, design: .default).weight(.semibold).monospacedDigit()
    public static let amountLarge = Font.system(.title, design: .default).weight(.bold).monospacedDigit()

    // MARK: Typewriter (receipt metadata)

    public static let stamp = Font.custom(typewriterBoldFontName, size: 12, relativeTo: .caption)
    public static let receiptLabel = Font.custom(typewriterFontName, size: 13, relativeTo: .caption)
    public static let receiptHeader = Font.custom(typewriterBoldFontName, size: 15, relativeTo: .subheadline)

    // MARK: Handwritten (user-entered content)

    public static let handwritten = Font.custom(handwrittenFontName, size: 19, relativeTo: .body)
    public static let handwrittenLarge = Font.custom(handwrittenFontName, size: 26, relativeTo: .title2)
    public static let handwrittenSmall = Font.custom(handwrittenLightFontName, size: 16, relativeTo: .callout)
}

public extension Text {
    /// Receipt-metadata treatment: typewriter, tracked-out, uppercased feel.
    func receiptLabelStyle() -> some View {
        self.font(BBFont.receiptLabel)
            .kerning(1.2)
            .foregroundStyle(BBColor.inkFaded)
            .textCase(.uppercase)
    }
}
