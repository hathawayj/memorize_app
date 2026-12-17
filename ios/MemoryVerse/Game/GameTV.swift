import SwiftUI
import UIKit

/// Wraps its children onto lines, left to right.
struct FlowLayout: Layout {
    var spacing: CGFloat = 10
    var lineSpacing: CGFloat = 10
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        // Report the full proposed width, so the lines are placed with the same width they were measured at.
        let laid = arrange(proposal.width ?? 600, subviews).size
        return CGSize(width: proposal.width ?? laid.width, height: laid.height)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (i, p) in arrange(bounds.width, subviews).points.enumerated() { subviews[i].place(at: CGPoint(x: bounds.minX + p.x, y: bounds.minY + p.y), proposal: .unspecified) }
    }
    private func arrange(_ width: CGFloat, _ subviews: Subviews) -> (size: CGSize, points: [CGPoint]) {
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0, maxX: CGFloat = 0
        var pts: [CGPoint] = []
        for s in subviews {
            let sz = s.sizeThatFits(.unspecified)
            if x > 0, x + sz.width > width { x = 0; y += rowH + lineSpacing; rowH = 0 }
            pts.append(CGPoint(x: x, y: y)); x += sz.width + spacing; rowH = max(rowH, sz.height); maxX = max(maxX, x - spacing)
        }
        return (CGSize(width: maxX, height: y + rowH), pts)
    }
}

/// The TV. A pure drawing of the engine's state: no rules, nothing to tap.
struct GameTVView: View {
    @ObservedObject var engine: GameEngine
    private let bg = Color(hex: 0x0E0F10), text = Color(hex: 0xE8E4DC), dim = Color(hex: 0xA39D93), gold = Color(hex: 0xD2AB61)

    var body: some View {
        GeometryReader { geo in
            let s = geo.size.width / 1920
            ZStack {
                bg
                switch engine.phase {
                case .lobby: lobby(s)
                case .wrap: wrap(s)
                default: board(s)
                }
                reactionLayer(s)
            }
        }
        .aspectRatio(16.0 / 9.0, contentMode: .fit)
    }

    private func f(_ size: CGFloat, _ s: CGFloat) -> Font { .custom("SortsMillGoudy-Regular", fixedSize: max(8, size * s)) }

    private func lobby(_ s: CGFloat) -> some View {
        VStack(spacing: 40 * s) {
            Text("MemoryVerse").font(f(110, s)).foregroundStyle(text)
            Text("Family game night").font(.system(size: 36 * s, weight: .semibold)).tracking(4 * s).textCase(.uppercase).foregroundStyle(dim)
            if !engine.players.isEmpty {
                FlowLayout(spacing: 24 * s, lineSpacing: 16 * s) {
                    ForEach(engine.players) { p in Text(engine.label(p)).font(f(54, s)).foregroundStyle(gold) }
                }.frame(maxWidth: 1400 * s)
            }
            Text("To join, open MemoryVerse › Family › Join a game, and enter  \(engine.code)")
                .font(.system(size: 34 * s)).foregroundStyle(dim)
        }.padding(80 * s)
    }

    private func board(_ s: CGFloat) -> some View {
        let b = engine.board
        return VStack(alignment: .leading, spacing: 28 * s) {
            Text(b.kicker).font(.system(size: 26 * s, weight: .semibold)).tracking(3 * s).textCase(.uppercase).foregroundStyle(dim)
            Text(b.reference).font(f(58, s)).foregroundStyle(text)
            if !b.words.isEmpty {
                FlowLayout(spacing: 16 * s, lineSpacing: 14 * s) { ForEach(Array(b.words.enumerated()), id: \.offset) { _, w in word(w, s) } }
            }
            if !b.headline.isEmpty { Text(b.headline).font(f(54, s)).foregroundStyle(gold).fixedSize(horizontal: false, vertical: true) }
            if !b.options.isEmpty { options(b.options, s) }
            if !b.rows.isEmpty { rows(b.rows, s) }
            if !b.detail.isEmpty { Text(b.detail).font(.system(size: 34 * s)).foregroundStyle(b.reveal ? gold : dim) }
            Spacer(minLength: 0)
            if b.rows.isEmpty { footer(s) }
        }
        .overlay(alignment: .topTrailing) { if let d = b.deadline { countdown(d, s).padding(.top, 50 * s).padding(.trailing, 90 * s) } }
        .padding(.horizontal, 96 * s).padding(.vertical, 64 * s)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func countdown(_ end: Date, _ s: CGFloat) -> some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { ctx in
            let left = max(0, end.timeIntervalSince(ctx.date))
            Text("\(Int(left.rounded(.up)))").font(f(120, s)).monospacedDigit().foregroundStyle(left <= 5 ? Color(hex: 0xE5806B) : gold)
        }
    }

    private func options(_ list: [TVOption], _ s: CGFloat) -> some View {
        let letters = Array("ABCDEFGHIJ")
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 24 * s), GridItem(.flexible(), spacing: 24 * s)], spacing: 24 * s) {
            ForEach(Array(list.enumerated()), id: \.offset) { i, o in
                VStack(alignment: .leading, spacing: 8 * s) {
                    HStack(alignment: .top, spacing: 16 * s) {
                        Text(String(letters[i % letters.count])).font(.system(size: 30 * s, weight: .bold)).foregroundStyle(dim).frame(width: 36 * s)
                        Text(o.text).font(f(44, s)).foregroundStyle(text).fixedSize(horizontal: false, vertical: true)
                    }
                    if !o.author.isEmpty {
                        HStack {
                            Text(o.author).font(.system(size: 28 * s, weight: .semibold)).foregroundStyle(o.state == .real ? Color(hex: 0x8BD1A0) : gold)
                            Spacer()
                            if o.votes > 0 { Text(String(repeating: "●", count: min(o.votes, 8))).font(.system(size: 26 * s)).foregroundStyle(gold) }
                        }
                    }
                }
                .padding(24 * s).frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 18 * s))
                .overlay(RoundedRectangle(cornerRadius: 18 * s).stroke(o.state == .real ? Color(hex: 0x8BD1A0) : (o.author.isEmpty ? Color.white.opacity(0.1) : gold.opacity(0.5)), lineWidth: o.state == .real ? 5 * s : 2 * s))
            }
        }
    }

    private func rows(_ list: [TVRow], _ s: CGFloat) -> some View {
        VStack(spacing: 14 * s) {
            ForEach(Array(list.enumerated()), id: \.offset) { _, r in
                HStack(spacing: 24 * s) {
                    Text(r.label).font(f(46, s)).foregroundStyle(r.state == .out ? dim.opacity(0.5) : (r.state == .good ? Color(hex: 0x8BD1A0) : text))
                        .strikethrough(r.state == .out).frame(width: 520 * s, alignment: .leading)
                    if let fr = r.fraction {
                        ZStack(alignment: .leading) {
                            Capsule().fill(dim.opacity(0.25)).frame(height: 22 * s)
                            Capsule().fill(r.state == .good ? Color(hex: 0x8BD1A0) : gold).frame(width: max(8 * s, 640 * s * fr), height: 22 * s)
                        }.frame(width: 640 * s, alignment: .leading)
                    }
                    Text(r.detail).font(.system(size: 36 * s, weight: .semibold)).foregroundStyle(r.state == .active ? gold : dim)
                    Spacer(minLength: 0)
                }
            }
        }.frame(maxWidth: 1500 * s, alignment: .leading)
    }

    /// Emoji sent from phones float up the right side for a few seconds.
    private func reactionLayer(_ s: CGFloat) -> some View {
        TimelineView(.animation) { ctx in
            ZStack {
                ForEach(engine.reactions) { r in
                    let age = ctx.date.timeIntervalSince(r.at)
                    if age >= 0 && age < 4 {
                        let lane = CGFloat(abs(r.id.hashValue) % 7)
                        VStack(spacing: 2 * s) {
                            Text(r.emoji).font(.system(size: 90 * s))
                            Text(r.name).font(.system(size: 22 * s, weight: .semibold)).foregroundStyle(text.opacity(0.8))
                        }
                        .position(x: 1920 * s - (150 + lane * 110) * s, y: (1000 - age * 230) * s)
                        .opacity(age > 3 ? 4 - age : 1)
                    }
                }
            }
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder private func word(_ w: TVWord, _ s: CGFloat) -> some View {
        switch w.state {
        case .shown: Text(w.text).font(f(50, s)).foregroundStyle(text)
        case .done: Text(w.text).font(f(50, s)).foregroundStyle(gold)
        case .hidden, .glow:
            Text(w.text).font(f(50, s)).foregroundStyle(.clear)
                .overlay(alignment: .bottom) { Rectangle().fill(w.state == .glow ? gold : dim.opacity(0.6)).frame(height: (w.state == .glow ? 6 : 3) * s) }
        }
    }

    private func footer(_ s: CGFloat) -> some View {
        let showScores = engine.phase == .between
        return VStack(alignment: .leading, spacing: 18 * s) {
            if engine.phase == .between {
                ForEach(engine.players.sorted { (engine.scores[$0.id] ?? 0) > (engine.scores[$1.id] ?? 0) }) { p in
                    HStack { Text(engine.label(p)).font(f(46, s)).foregroundStyle(text); Spacer(); Text("\(engine.scores[p.id] ?? 0)").font(f(46, s)).foregroundStyle(gold) }
                        .frame(maxWidth: 900 * s)
                }
            }
            HStack(spacing: 28 * s) {
                ForEach(engine.players) { p in
                    HStack(spacing: 10 * s) {
                        Circle().fill(engine.board.answered.contains(p.id) ? gold : dim.opacity(0.35)).frame(width: 22 * s, height: 22 * s)
                        Text(engine.label(p)).font(.system(size: 30 * s, weight: engine.board.speaker == p.id ? .bold : .regular)).foregroundStyle(engine.board.speaker == p.id ? gold : dim)
                    }
                }
                Spacer()
                if engine.mode.showsMeter && engine.phase == .play { meter(s) }
            }
            if showScores { EmptyView() }
        }
    }

    private func meter(_ s: CGFloat) -> some View {
        let frac = min(1, Double(engine.meter) / Double(max(1, engine.meterGoal)))
        return HStack(spacing: 14 * s) {
            Text("Family").font(.system(size: 26 * s)).foregroundStyle(dim)
            ZStack(alignment: .leading) {
                Capsule().fill(dim.opacity(0.3)).frame(width: 360 * s, height: 20 * s)
                Capsule().fill(gold).frame(width: 360 * s * frac, height: 20 * s)
            }
        }
    }

    private func wrap(_ s: CGFloat) -> some View {
        VStack(spacing: 36 * s) {
            Text("Well done").font(.system(size: 30 * s, weight: .semibold)).tracking(4 * s).textCase(.uppercase).foregroundStyle(dim)
            VStack(spacing: 22 * s) {
                Text(engine.verse.ref).font(f(64, s)).foregroundStyle(Color(hex: 0x2C2A2A))
                Text(engine.verse.text).font(f(40, s)).foregroundStyle(Color(hex: 0x2C2A2A)).multilineTextAlignment(.center)
                Text(engine.players.map(\.name).joined(separator: " · ")).font(.system(size: 28 * s)).foregroundStyle(Color(hex: 0x6B5F48))
            }
            .padding(60 * s).frame(maxWidth: 1200 * s).background(Color(hex: 0xF8EFCF), in: RoundedRectangle(cornerRadius: 18 * s))
            .overlay(alignment: .topTrailing) { Ribbon().fill(Theme.band).frame(width: 46 * s, height: 110 * s).padding(.trailing, 70 * s) }
            HStack(spacing: 60 * s) {
                if engine.showsMeterAtWrap { Text("Family \(engine.meter) of \(engine.meterGoal)").font(f(44, s)).foregroundStyle(gold) }
                if engine.showsScoresAtWrap {
                    ForEach(engine.players.sorted { (engine.scores[$0.id] ?? 0) > (engine.scores[$1.id] ?? 0) }) { p in
                        Text("\(p.name) \(engine.scores[p.id] ?? 0)").font(f(44, s)).foregroundStyle(text)
                    }
                }
            }
            if !engine.awards.isEmpty {
                VStack(spacing: 8 * s) { ForEach(engine.awards, id: \.self) { Text($0).font(f(38, s)).foregroundStyle(gold) } }
            }
            Text("A memento for the attic").font(.system(size: 30 * s)).foregroundStyle(dim)
        }.padding(60 * s)
    }
}

/// A TV connected by AirPlay or a cable: the app draws the game there, and the phone stays the host.
final class TVSceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let ws = scene as? UIWindowScene else { return }
        let w = UIWindow(windowScene: ws)
        w.rootViewController = UIHostingController(rootView: TVRoot())
        w.isHidden = false
        window = w
    }
}

private struct TVRoot: View {
    var body: some View { GameTVView(engine: GameEngine.shared).background(Color(hex: 0x0E0F10)).ignoresSafeArea() }
}
