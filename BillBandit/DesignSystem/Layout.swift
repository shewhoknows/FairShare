import SwiftUI

/// Spacing, radius and shadow tokens. Receipt cards use small radii and a
/// soft paper shadow; buttons are friendlier and rounder.
public enum BBLayout {
    public static let spacingXS: CGFloat = 4
    public static let spacingS: CGFloat = 8
    public static let spacingM: CGFloat = 16
    public static let spacingL: CGFloat = 24
    public static let spacingXL: CGFloat = 32

    public static let radiusReceipt: CGFloat = 6
    public static let radiusButton: CGFloat = 14
    public static let radiusChip: CGFloat = 10

    public static let paperShadowColor = Color.black.opacity(0.18)
    public static let paperShadowRadius: CGFloat = 8
    public static let paperShadowY: CGFloat = 4
}
