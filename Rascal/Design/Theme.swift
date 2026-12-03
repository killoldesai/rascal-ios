import SwiftUI
import UIKit

/// Rascal's colour system (see design canvas style note).
/// Each section owns one bright flat colour; `shade` is its darker drop-shadow tone.
enum Theme {
    static let ink = Color(hex: 0x1E2433)
    static let inkSoft = Color(hex: 0x4A5163)

    static let teal = Color(hex: 0x2BB8CC)
    static let tealShade = Color(hex: 0x1C8E9F)
    static let sunshine = Color(hex: 0xFFC845)
    static let sunshineShade = Color(hex: 0xD9A21F)
    static let sky = Color(hex: 0x5AA9F5)
    static let skyShade = Color(hex: 0x3A86D1)
    static let mint = Color(hex: 0x3CC79A)
    static let mintShade = Color(hex: 0x26A079)
    static let coral = Color(hex: 0xFF8A65)
    static let coralShade = Color(hex: 0xE0663F)
    static let grape = Color(hex: 0x6C5CE7)
    static let grapeShade = Color(hex: 0x4A3DB8)
    static let lilac = Color(hex: 0xB9A7F7)
    static let lilacShade = Color(hex: 0x8E7AE0)
    static let night = Color(hex: 0x24324F)
    static let bandana = Color(hex: 0xD6342B)
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

extension Font {
    /// The design's type pair: Fredoka for headlines, Nunito for everything else (OFL fonts bundled in
    /// Resources/Fonts). If a font ever fails to load, text falls back to the system rounded face.
    static func rascal(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        let headline = size >= 22
        guard headline ? RascalFonts.hasFredoka : RascalFonts.hasNunito else {
            return .system(size: size, weight: weight, design: .rounded)
        }
        return .custom(headline ? "Fredoka" : "Nunito", size: size).weight(weight)
    }
}

/// Whether the bundled fonts loaded. Checked once, not on every Text.
enum RascalFonts {
    static let hasFredoka = UIFont.familyNames.contains("Fredoka")
    static let hasNunito = UIFont.familyNames.contains("Nunito")
}

/// Chunky white button with a darker drop shadow that "presses down" when tapped.
struct ChunkyButtonStyle: ButtonStyle {
    var fill: Color = .white
    var text: Color = Theme.ink
    var shade: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.rascal(19, .heavy))
            .foregroundStyle(text)
            .frame(maxWidth: .infinity, minHeight: 60)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(fill))
            .offset(y: configuration.isPressed ? 4 : 0)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(shade)
                    .offset(y: 5)
            )
            .animation(.spring(response: 0.18, dampingFraction: 0.6), value: configuration.isPressed)
    }
}
