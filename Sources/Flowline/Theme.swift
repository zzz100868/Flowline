import SwiftUI
import CoreText
import AppKit

enum Palette {
    static let canvas = Color(hex: "FCFCFB")
    static let white = Color.white
    static let text = Color(hex: "242422")
    static let secondaryText = Color(hex: "92928F")
    static let tertiaryText = Color(hex: "BABAB6")
    static let line = Color(hex: "EAEAE7")
    static let chip = Color(hex: "F2F2F0")
    static let morning = Color(hex: "F7C438")
    static let afternoon = Color(hex: "FF7E32")
    static let evening = Color(hex: "6C77DB")
    static let warning = Color(hex: "FF6A55")
}

enum AppFonts {
    static func registerBundledFonts() {
        ["Inter-Regular", "Inter-SemiBold", "Outfit-Bold", "Outfit-SemiBold"].forEach { name in
            guard let url = Bundle.main.url(forResource: name, withExtension: "ttf") else { return }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    static func body(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .custom("Inter", size: size).weight(weight)
    }

    static func display(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .custom("Outfit", size: size).weight(weight)
    }
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        let value = UInt64(cleaned, radix: 16) ?? 0
        self.init(
            red: Double((value >> 16) & 0xff) / 255,
            green: Double((value >> 8) & 0xff) / 255,
            blue: Double(value & 0xff) / 255
        )
    }

    var hexRGB: String? {
        guard let color = NSColor(self).usingColorSpace(.sRGB) else { return nil }
        return String(
            format: "%02X%02X%02X",
            Int((color.redComponent * 255).rounded()),
            Int((color.greenComponent * 255).rounded()),
            Int((color.blueComponent * 255).rounded())
        )
    }
}

struct CalflowPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        CalflowInteractiveBody(label: configuration.label, isPressed: configuration.isPressed)
    }
}

private struct CalflowInteractiveBody<Label: View>: View {
    let label: Label
    let isPressed: Bool
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @AppStorage("reduceMotion") private var appReduceMotion = false
    @State private var isHovered = false

    private var reduceMotion: Bool { systemReduceMotion || appReduceMotion }

    var body: some View {
        label
            .frame(minWidth: 40, minHeight: 40)
            .contentShape(Rectangle())
            .scaleEffect(isPressed ? 0.965 : (isHovered && !reduceMotion ? 1.012 : 1))
            .opacity(isPressed ? 0.76 : (isHovered ? 0.9 : 1))
            .animation(reduceMotion ? nil : .spring(response: 0.2, dampingFraction: 0.72), value: isPressed)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: isHovered)
            .onHover { isHovered = $0 }
    }
}

extension View {
    func calflowCard(radius: CGFloat = 15) -> some View {
        self
            .background(Palette.white)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(Color.black.opacity(0.055), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.035), radius: 10, y: 4)
    }
}
