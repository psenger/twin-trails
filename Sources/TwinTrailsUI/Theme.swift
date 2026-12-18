import SwiftUI
import TwinTrailsEngine

public enum TwinTrailsTheme {
    public static let washiBackground = Color(red: 0.96, green: 0.94, blue: 0.89)
    public static let cardSurface = Color(red: 0.99, green: 0.97, blue: 0.93)
    public static let subtleBorder = Color(red: 0.78, green: 0.72, blue: 0.62)
    public static let sumiInk = Color(red: 0.16, green: 0.14, blue: 0.18)
    public static let mutedInk = Color(red: 0.42, green: 0.38, blue: 0.34)

    public static let purplePrimary = Color(red: 0.42, green: 0.25, blue: 0.63)
    public static let purpleLight = Color(red: 0.93, green: 0.89, blue: 0.98)
    public static let greenPrimary = Color(red: 0.15, green: 0.48, blue: 0.34)
    public static let greenLight = Color(red: 0.89, green: 0.96, blue: 0.92)

    public static let vermilion = Color(red: 0.87, green: 0.38, blue: 0.17)
    public static let gold = Color(red: 0.88, green: 0.70, blue: 0.24)
    public static let coastalBlue = Color(red: 0.24, green: 0.36, blue: 0.46)

    public static func primaryColor(for color: PlayerColor) -> Color {
        color == .purple ? purplePrimary : greenPrimary
    }

    public static func tintColor(for color: PlayerColor) -> Color {
        color == .purple ? purpleLight : greenLight
    }
}
