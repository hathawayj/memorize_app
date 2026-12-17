import SwiftUI

/// An index card: paper deepens with study days, a coral bookmark marks the corner.
struct PaperCard<Content: View>: View {
    let stock: Stock
    var minHeight: CGFloat = 360
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .padding(.horizontal, 22).padding(.top, 24).padding(.bottom, 16)
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .topLeading)
            .background(Theme.paper(stock))
            .overlay(alignment: .topTrailing) {
                Ribbon().fill(Theme.band).frame(width: 20, height: 44).padding(.trailing, 24).accessibilityHidden(true)
            }
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Theme.edge(stock), lineWidth: 1))
            .background(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.edge(stock)).offset(y: 6).padding(.horizontal, 3)
            }
            .shadow(color: .black.opacity(0.18), radius: 14, y: 10)
    }
}

struct CardHeading: View {
    let card: Card
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(card.ref).font(.verse(30, relativeTo: .title)).foregroundStyle(Theme.cardInk)
                Text(card.edition).font(.caption.weight(.semibold)).foregroundStyle(Theme.cardInk2)
            }
            .padding(.trailing, 36)
            Divider().overlay(Theme.edge(card.stock))
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Study days pencilled at the foot of the card: daily, weekly and monthly boxes.
struct TrackingStrip: View {
    let card: Card

    var body: some View {
        let studied = Set(card.studies)
        let weekday = Schedule.weekday(card.start)
        let labels = ["M", "T", "W", "Th", "F", "S", "Su"]
        let monthly = card.studies.filter { Schedule.phase(start: card.start, today: $0) == .monthly }
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 18) {
                group("Daily") {
                    ForEach(0..<7, id: \.self) { i in
                        mark(labels[i], on: studied.contains(card.start + (i + 8 - weekday) % 7), date: card.start + (i + 8 - weekday) % 7)
                    }
                }
                group("Weekly") {
                    ForEach(1..<5, id: \.self) { i in mark(String(i), on: studied.contains(card.start + 7 * i), date: card.start + 7 * i) }
                }
            }
            group("Monthly · day \(Schedule.dayOfMonth(card.start))") {
                if monthly.isEmpty { Text("—").foregroundStyle(Theme.cardInk2) }
                else {
                    Text(String(repeating: "I", count: monthly.count)).font(.system(.callout, design: .serif)).tracking(2)
                        .foregroundStyle(Theme.cardInk)
                }
            }
        }
        .padding(.top, 10)
        .overlay(alignment: .top) { Divider().overlay(Theme.edge(card.stock)) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Study marks: \(card.studies.count) study days, \(monthly.count) monthly reviews")
    }

    private func group<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title.uppercased()).font(.system(size: 10, weight: .semibold)).tracking(1).foregroundStyle(Theme.cardInk2)
            HStack(spacing: 3) { content() }
        }
    }

    private func mark(_ label: String, on: Bool, date: Int) -> some View {
        Text(label).font(.system(size: 13, design: .serif))
            .frame(minWidth: 21, minHeight: 21)
            .foregroundStyle(on ? Theme.cardInk : Theme.cardInk2)
            .overlay(RoundedRectangle(cornerRadius: 4).stroke(on ? Theme.cardInk : Theme.cardInk2, lineWidth: 1))
            .overlay { if on { Rectangle().fill(Theme.cardInk).frame(height: 2).rotationEffect(.degrees(-49)).padding(.horizontal, -2) } }
    }
}

struct PillButton: View {
    let title: String
    var systemImage: String?
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(title)
                if let systemImage { Image(systemName: systemImage) }
            }
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 14).frame(minHeight: 40)
            .foregroundStyle(Theme.cardInk)
            .background(.white.opacity(0.4), in: Capsule())
            .overlay(Capsule().stroke(Theme.cardInk2.opacity(0.4)))
        }
        .buttonStyle(.plain)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline).frame(maxWidth: .infinity, minHeight: 50)
            .foregroundStyle(Theme.onAccent)
            .background(Theme.accent.opacity(configuration.isPressed ? 0.8 : 1), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline).frame(maxWidth: .infinity, minHeight: 50)
            .foregroundStyle(Theme.ink)
            .background(Theme.surface.opacity(configuration.isPressed ? 0.6 : 1), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.line))
    }
}

/// A segmented control that matches the web app's rounded tool bar.
struct Segmented: View {
    let options: [String]
    @Binding var selection: Int
    var body: some View {
        HStack(spacing: 2) {
            ForEach(options.indices, id: \.self) { i in
                Button { selection = i } label: {
                    Text(options[i]).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 40)
                        .foregroundStyle(selection == i ? Theme.ink : Theme.ink2)
                        .background(selection == i ? Theme.surface : .clear, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                        .shadow(color: selection == i ? .black.opacity(0.15) : .clear, radius: 2, y: 1)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == i ? .isSelected : [])
            }
        }
        .padding(3).background(Theme.surface2, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

struct WelcomePanel<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title).font(.verse(30, relativeTo: .title)).foregroundStyle(Theme.ink)
            content
        }
        .padding(22).frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Theme.line))
    }
}

/// Verse text at the largest size that fits the box, shrinking to a floor; only then does it scroll.
struct FitVerse: View {
    let text: String
    var height: CGFloat = 330
    var maxSize: CGFloat = 34
    var floorSize: CGFloat = 19
    @ScaledMetric private var scale: CGFloat = 1

    var body: some View {
        GeometryReader { geo in
            let size = Self.fit(text, width: geo.size.width, height: geo.size.height, maxSize: maxSize * scale, floorSize: floorSize * scale)
            ScrollView {
                Text(text).font(.verse(size, relativeTo: .title2)).lineSpacing(0)
                    .foregroundStyle(Theme.cardInk).frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 2)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .frame(height: height)
    }

    static func fit(_ text: String, width: CGFloat, height: CGFloat, maxSize: CGFloat, floorSize: CGFloat) -> CGFloat {
        guard width > 0, height > 0 else { return floorSize }
        func fits(_ size: CGFloat) -> Bool {
            let font = UIFont(name: "SortsMillGoudy-Regular", size: size) ?? .systemFont(ofSize: size)
            let box = (text as NSString).boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude),
                                                      options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: font], context: nil)
            return ceil(box.height) + 4 <= height
        }
        var low = floorSize, high = max(maxSize, floorSize)
        if fits(high) { return high }
        while high - low > 0.5 {
            let mid = (low + high) / 2
            if fits(mid) { low = mid } else { high = mid }
        }
        return fits(low) ? low : floorSize
    }
}
