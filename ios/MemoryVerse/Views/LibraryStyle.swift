import SwiftUI

/// The reading face for verses in the Library. Chosen by the person, kept on this phone.
enum LibFont: String, CaseIterable, Identifiable {
    case goudy, serif, sans, rounded
    var id: String { rawValue }
    var title: String {
        switch self { case .goudy: "Goudy"; case .serif: "Serif"; case .sans: "Sans"; case .rounded: "Rounded" }
    }
    func font(_ size: CGFloat) -> Font {
        switch self {
        case .goudy: .custom("SortsMillGoudy-Regular", fixedSize: size)
        case .serif: .system(size: size, design: .serif)
        case .sans: .system(size: size)
        case .rounded: .system(size: size, design: .rounded)
        }
    }
}

enum LibPrefs {
    static let sizeKey = "mv.lib.size", fontKey = "mv.lib.font"
    static let defaultSize = 20.0, range = 15.0...38.0
}

/// A small panel: text size and typeface, with a live sample.
struct ReadingStylePanel: View {
    @AppStorage(LibPrefs.sizeKey) private var size = LibPrefs.defaultSize
    @AppStorage(LibPrefs.fontKey) private var fontName = LibFont.goudy.rawValue
    private var face: LibFont { LibFont(rawValue: fontName) ?? .goudy }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("The Lord is my shepherd; I shall not want.")
                .font(face.font(size)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 90, alignment: .leading).padding(12)
                .background(Theme.paper(.ivory), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .foregroundColor(Theme.cardInk)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Text size").font(.subheadline.weight(.semibold))
                    Spacer()
                    Text("\(Int(size)) pt").font(.subheadline).foregroundStyle(Theme.ink2).monospacedDigit()
                }
                HStack(spacing: 10) {
                    Image(systemName: "textformat.size.smaller").foregroundStyle(Theme.ink2)
                    Slider(value: $size, in: LibPrefs.range, step: 1).tint(Theme.accent)
                        .accessibilityLabel("Text size").accessibilityValue("\(Int(size)) points")
                    Image(systemName: "textformat.size.larger").foregroundStyle(Theme.ink2)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Typeface").font(.subheadline.weight(.semibold))
                HStack(spacing: 8) {
                    ForEach(LibFont.allCases) { f in
                        Button { fontName = f.rawValue } label: {
                            VStack(spacing: 2) {
                                Text("Aa").font(f.font(24)).foregroundStyle(Theme.ink)
                                Text(f.title).font(.caption2).foregroundStyle(Theme.ink2)
                            }
                            .frame(maxWidth: .infinity, minHeight: 56)
                            .background(f == face ? Theme.accent.opacity(0.14) : Theme.surface2.opacity(0.6), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(f == face ? Theme.accent : .clear, lineWidth: 2))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(f.title).accessibilityAddTraits(f == face ? .isSelected : [])
                    }
                }
            }

            Button("Reset") { size = LibPrefs.defaultSize; fontName = LibFont.goudy.rawValue }
                .font(.subheadline).foregroundStyle(Theme.accent).frame(minHeight: 44)
        }
        .padding(18).frame(width: 340)
        .background(Theme.bg)
    }
}
