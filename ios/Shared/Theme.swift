import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 255) / 255, green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255)
    }
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(Color(hex: dark)) : UIColor(Color(hex: light)) })
    }
}

enum Theme {
    static let indigo = Color(hex: 0x292550)
    static let band = Color(hex: 0xD9604F)
    static let bg = Color(light: 0xF4F1EA, dark: 0x14121F)
    static let surface = Color(light: 0xFFFDF8, dark: 0x1D1A2E)
    static let surface2 = Color(light: 0xEBE7DC, dark: 0x272339)
    static let line = Color(light: 0xDDD7C8, dark: 0x352F4D)
    static let ink = Color(light: 0x242038, dark: 0xF1ECDE)
    static let ink2 = Color(light: 0x5C586B, dark: 0xAAA5BD)
    static let accent = Color(light: 0x292550, dark: 0xB9B1FF)
    static let onAccent = Color(light: 0xFFFAF0, dark: 0x17142A)
    static let ok = Color(light: 0x2F6B55, dark: 0x7FD1B0)
    static let cardInk = Color(hex: 0x2C2A2A)
    static let cardInk2 = Color(hex: 0x6B5F48)

    static func paper(_ stock: Stock) -> Color {
        switch stock {
        case .ivory: Color(hex: 0xFFFDF5)
        case .cream: Color(hex: 0xF8EFCF)
        case .honey: Color(hex: 0xF0DFA9)
        case .amber: Color(hex: 0xE6C78B)
        }
    }
    static func edge(_ stock: Stock) -> Color {
        switch stock {
        case .ivory: Color(hex: 0xE2DCC8)
        case .cream: Color(hex: 0xD6C48F)
        case .honey: Color(hex: 0xC9A762)
        case .amber: Color(hex: 0xB58A4C)
        }
    }
}

extension Font {
    /// Sorts Mill Goudy for scripture and headings.
    static func verse(_ size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom("SortsMillGoudy-Regular", size: size, relativeTo: style)
    }
}

/// The coral bookmark in the corner of a card.
struct Ribbon: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.midX, y: r.maxY * 0.78))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}
