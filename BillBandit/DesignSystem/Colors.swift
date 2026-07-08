import SwiftUI

/// BillBandit palette. Cobalt app surfaces, warm cream receipt paper,
/// inked text, and a couple of stamp accents. All UI color decisions go
/// through these tokens — no raw Color literals in views.
public enum BBColor {

    // Cobalt surfaces (the "table" the receipts sit on)
    public static let cobalt = Color(red: 0.114, green: 0.247, blue: 0.749)        // #1D3FBF
    public static let cobaltDeep = Color(red: 0.071, green: 0.165, blue: 0.553)    // #122A8D
    public static let cobaltBright = Color(red: 0.306, green: 0.420, blue: 0.878)  // #4E6BE0
    public static let onCobalt = Color(red: 0.973, green: 0.965, blue: 0.929)      // cream-white text on cobalt
    public static let onCobaltFaded = Color(red: 0.973, green: 0.965, blue: 0.929).opacity(0.68)

    // Receipt paper
    public static let cream = Color(red: 0.984, green: 0.957, blue: 0.894)         // #FBF4E4
    public static let creamDeep = Color(red: 0.945, green: 0.902, blue: 0.800)     // #F1E6CC
    public static let paperLine = Color(red: 0.804, green: 0.749, blue: 0.627)     // ruled-line beige

    // Ink
    public static let ink = Color(red: 0.125, green: 0.114, blue: 0.090)           // #201D17
    public static let inkFaded = Color(red: 0.420, green: 0.388, blue: 0.325)      // #6B6353
    public static let inkBlue = Color(red: 0.098, green: 0.180, blue: 0.502)       // handwriting ballpoint blue

    // Accents
    public static let stampRed = Color(red: 0.761, green: 0.294, blue: 0.200)      // "you owe" / destructive / seals
    public static let ledgerGreen = Color(red: 0.243, green: 0.486, blue: 0.310)   // "owed to you" / success
    public static let sealGold = Color(red: 0.851, green: 0.643, blue: 0.255)      // premium stamp gold

    /// Positive/negative tint for a signed balance.
    public static func balanceTint(forNet net: Int) -> Color {
        if net > 0 { return ledgerGreen }
        if net < 0 { return stampRed }
        return inkFaded
    }
}
