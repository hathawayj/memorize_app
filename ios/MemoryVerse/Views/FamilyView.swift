import CloudKit
import SwiftUI

struct FamilyView: View {
    enum Part { case share, games }
    var section: Part = .share
    @EnvironmentObject var model: AppModel
    @ObservedObject private var cloud = CloudSync.shared
    @State private var showCreate = false
    @State private var selected: ReceivedShare?
    @State private var joining = false
    @State private var showStats = false
    @State private var nights = GameHistory.load().count
    @State private var mementos = MementoShelf.load()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(section == .share ? "Share" : "Games").font(.verse(36, relativeTo: .largeTitle)).foregroundStyle(Theme.ink)
                if section == .games { gameNight }
                if section == .share {
                    statusRow
                    attic
                    mine
                }
            }
            .padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 30)
        }
        .background(Theme.bg)
        .refreshable { await cloud.syncNow() }
        .sheet(isPresented: $showCreate) { CreateShareSheet() }
        .onChange(of: model.gameHostOpen) { _, open in if !open { mementos = MementoShelf.load(); nights = GameHistory.load().count } }
        .sheet(isPresented: $joining) { GameJoinView() }
        .sheet(isPresented: $showStats, onDismiss: { nights = GameHistory.load().count }) { GameStatsView() }
        .onAppear {
            mementos = MementoShelf.load()
            if section == .games, ProcessInfo.processInfo.arguments.contains("-gameDemo") || ProcessInfo.processInfo.arguments.contains("-gameSetup") { model.gameHostOpen = true }
            if section == .games, ProcessInfo.processInfo.arguments.contains("-showStats") { showStats = true }
        }
        .sheet(item: $selected) { SharedDetailView(share: $0) }
    }

    private var gameNight: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "gamecontroller.fill").foregroundStyle(Theme.accent)
                Text("Family game night").font(.verse(24, relativeTo: .title3)).foregroundStyle(Theme.ink)
            }
            Text("Play with the verses you're learning. The TV is the board and every phone is a controller. Pick the games, see the rules, and check the history here.").font(.footnote).foregroundStyle(Theme.ink2)
            HStack(spacing: 10) {
                Button { model.gameHostOpen = true } label: { Text(GameEngine.shared.hosting ? "Back to the game" : "Host a game").font(.headline).frame(maxWidth: .infinity, minHeight: 48) }.buttonStyle(.borderedProminent).tint(Theme.accent)
                Button { joining = true } label: { Text("Join a game").font(.headline).frame(maxWidth: .infinity, minHeight: 48) }.buttonStyle(.bordered).tint(Theme.accent)
            }
            Button { showStats = true } label: {
                Label(nights == 0 ? "Game history" : "Game history · \(nights) \(nights == 1 ? "night" : "nights")", systemImage: "chart.bar").font(.subheadline.weight(.semibold)).frame(minHeight: 44)
            }
            if !mementos.isEmpty {
                Text("Mementos").font(.caption.weight(.semibold)).foregroundStyle(Theme.ink2).padding(.top, 4)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(mementos) { m in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(m.ref).font(.verse(18, relativeTo: .headline)).foregroundStyle(Theme.cardInk)
                                Text(m.names.joined(separator: ", ")).font(.caption2).foregroundStyle(Theme.cardInk2).lineLimit(1)
                                Text(m.date.formatted(date: .abbreviated, time: .omitted)).font(.caption2).foregroundStyle(Theme.cardInk2)
                            }
                            .padding(12).frame(width: 170, alignment: .leading).background(Theme.paper(.cream), in: RoundedRectangle(cornerRadius: 8))
                            .overlay(alignment: .topTrailing) { Ribbon().fill(Theme.band).frame(width: 10, height: 24).padding(.trailing, 10) }
                        }
                    }
                }
            }
        }
        .padding(16).background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Theme.line))
    }

    private var statusRow: some View {
        HStack(spacing: 8) {
            Image(systemName: cloud.status == .ready ? "checkmark.icloud" : cloud.status == .noAccount ? "icloud.slash" : "icloud")
            Text(cloud.status.text).font(.footnote)
            Spacer()
            Button("Sync now") { Task { await cloud.syncNow() } }.font(.footnote.weight(.semibold))
        }
        .foregroundStyle(Theme.ink2)
    }

    // MARK: Boxes in the attic

    private var attic: some View {
        VStack(spacing: 22) {
            if cloud.received.isEmpty {
                VStack(spacing: 8) {
                    Text("Nothing shared with you yet").font(.verse(24)).foregroundStyle(Color(hex: 0x3D3426))
                    Text("When someone sends you a MemoryVerse invitation, open it and their box will appear here.")
                        .font(.footnote).foregroundStyle(Color(hex: 0x5B4F3A)).multilineTextAlignment(.center)
                }
                .padding(20).frame(maxWidth: .infinity).background(Color(hex: 0xF4EAD0), in: RoundedRectangle(cornerRadius: 16))
            }
            ForEach(Array(cloud.received.enumerated()), id: \.element.id) { i, item in
                Button { selected = item } label: { AtticBox(share: item, index: i) }.buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16).padding(.top, 34).padding(.bottom, 28)
        .frame(maxWidth: .infinity)
        .background(
            ZStack {
                LinearGradient(colors: [Color(hex: 0x41302A), Color(hex: 0x2B211D), Color(hex: 0x241B18)], startPoint: .top, endPoint: .bottom)
                RadialGradient(colors: [Color(hex: 0xFFD9A0).opacity(0.28), .clear], center: .topTrailing, startRadius: 4, endRadius: 320)
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.25), radius: 12, y: 8)
    }

    // MARK: What I share

    private var mine: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("What I share").font(.headline).foregroundStyle(Theme.ink)
            Button { showCreate = true } label: { Label("Share with someone", systemImage: "square.and.arrow.up") }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(cloud.status == .noAccount)
            if model.profile.shares.isEmpty {
                Text("You haven’t shared anything. You choose exactly what each person can see.").font(.footnote).foregroundStyle(Theme.ink2)
            }
            ForEach(model.profile.shares) { owned in OwnedShareRow(owned: owned) }
        }
    }
}

struct OwnedShareRow: View {
    let owned: OwnedShare
    @ObservedObject private var cloud = CloudSync.shared
    @State private var loaded = false
    @State private var found: (share: CKShare, people: [CloudSync.Person])?
    @State private var manage: ShareBox?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(ShareLevel(rawValue: owned.level)?.title ?? owned.level).font(.subheadline.weight(.semibold))
                    Text(owned.label.isEmpty ? "Anyone with the invitation" : "For \(owned.label)" + (owned.live ? " · kept up to date" : ""))
                        .font(.footnote).foregroundStyle(Theme.ink2)
                }
                Spacer()
                Button("Stop", role: .destructive) { Task { await cloud.stopSharing(owned) } }.font(.footnote.weight(.semibold))
            }
            if !loaded {
                HStack(spacing: 8) { ProgressView().controlSize(.small); Text("Checking who has it…").font(.footnote).foregroundStyle(Theme.ink2) }
            } else if let found {
                if found.people.isEmpty {
                    Text("Nobody has been invited yet.").font(.footnote).foregroundStyle(Theme.ink2)
                }
                ForEach(found.people) { p in
                    HStack {
                        Image(systemName: p.status == "Joined" ? "checkmark.circle.fill" : "clock").foregroundStyle(p.status == "Joined" ? Theme.accent : Theme.ink2)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(p.name).font(.subheadline)
                            Text("\(p.status) · \(p.access)").font(.caption).foregroundStyle(Theme.ink2)
                        }
                    }
                }
                Button("Add or remove people") { manage = ShareBox(share: found.share) }.font(.footnote.weight(.semibold))
            } else {
                Text("Couldn’t read the list from iCloud right now.").font(.footnote).foregroundStyle(Theme.ink2)
            }
        }
        .padding(12).background(Theme.surface, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line))
        .task { found = await cloud.people(of: owned); loaded = true }
        .sheet(item: $manage, onDismiss: { Task { found = await cloud.people(of: owned) } }) { box in
            CloudSharingView(share: box.share, container: cloud.container_) { manage = nil }.ignoresSafeArea()
        }
    }
}

/// A box of mementos: kraft cardboard, a lid, twine and a taped label.
struct AtticBox: View {
    let share: ReceivedShare
    let index: Int

    private var kraft: (Color, Color) {
        switch index % 3 {
        case 0: (Color(hex: 0xC39A69), Color(hex: 0xA27A4E))
        case 1: (Color(hex: 0x7F9078), Color(hex: 0x62735C))
        default: (Color(hex: 0xB5694F), Color(hex: 0x92503B))
        }
    }

    var body: some View {
        let (body, lid) = kraft
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 6).fill(body).frame(height: 118)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color(hex: 0x6D5033)))
                .shadow(color: .black.opacity(0.6), radius: 10, y: 8)
            RoundedRectangle(cornerRadius: 5).fill(lid).frame(height: 28).padding(.horizontal, -7).offset(y: -13)
                .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color(hex: 0x5F4429)).padding(.horizontal, -7).offset(y: -13))
            Rectangle().fill(Color(hex: 0xE0D2A8)).frame(width: 5, height: 131).offset(x: 54, y: -13)
            VStack(spacing: 2) {
                Text(share.ownerName).font(.verse(26)).foregroundStyle(Color(hex: 0x3D3426)).lineLimit(1).minimumScaleFactor(0.6)
                Text("\(share.level.noun.capitalized) · \(share.snapshot.cards.count) verses").font(.caption).foregroundStyle(Color(hex: 0x5B4F3A))
            }
            .padding(.horizontal, 18).padding(.vertical, 8)
            .background(Color(hex: 0xF4EAD0)).overlay(Rectangle().stroke(Color(hex: 0xA58D5D)))
            .rotationEffect(.degrees(-1))
            .overlay(alignment: .top) { Rectangle().fill(Color(hex: 0xEBDCA8).opacity(0.8)).frame(width: 54, height: 16).rotationEffect(.degrees(-3)).offset(y: -9) }
            .frame(maxWidth: .infinity).padding(.top, 38)
        }
        .rotationEffect(.degrees(index % 3 == 1 ? 0.7 : index % 3 == 2 ? -0.8 : 0))
        .padding(.horizontal, index % 3 == 1 ? 12 : index % 3 == 2 ? 22 : 0)
        .padding(.top, 14)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(share.ownerName), \(share.level.noun), \(share.snapshot.cards.count) verses")
    }
}

// MARK: Creating a share

struct CreateShareSheet: View {
    /// When set, only these cards are shared (chosen in Edit box). The week level is not offered then.
    var only: Set<String>? = nil
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var cloud = CloudSync.shared
    @State private var level = ShareLevel.plan
    @State private var label = ""
    @State private var live = true
    @State private var working = false
    @State private var error = ""
    @State private var pending: CKShare?

    private var count: Int { SharedSnapshot.make(profile: model.profile, level: level, day: model.day, only: only).cards.count }
    private var levels: [ShareLevel] { only == nil ? ShareLevel.allCases : ShareLevel.allCases.filter { $0 != .week } }

    var body: some View {
        NavigationStack {
            Form {
                Section("What to share") {
                    Picker("Share", selection: $level) { ForEach(levels) { Text($0.title).tag($0) } }.pickerStyle(.inline).labelsHidden()
                    Text(SharedSnapshot.summary(level: level, count: count)).font(.callout)
                }
                Section("Who is it for?") {
                    TextField("Name (just for your reference)", text: $label)
                }
                if level == .week {
                    Section {
                        Toggle("Always share my week", isOn: $live)
                        Text(live ? "Your new practice is added automatically while MemoryVerse syncs. Stopping sharing removes access." : "They get this week as it is now.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
                Section {
                    Button { create() } label: { HStack { if working { ProgressView() }; Text("Choose how to send the invitation") } }
                        .disabled(working || count == 0)
                    if count == 0 { Text("Practice a verse this week first, or choose a box.").font(.footnote).foregroundStyle(.secondary) }
                    if !error.isEmpty { Text(error).font(.footnote).foregroundStyle(.red) }
                } footer: { Text("Invitations go through Messages, Mail or AirDrop. Recipients can only read, and you can stop sharing at any time.") }
            }
            .navigationTitle("Share").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
            .sheet(item: Binding(get: { pending.map { ShareBox(share: $0) } }, set: { if $0 == nil { pending = nil } })) { box in
                CloudSharingView(share: box.share, container: cloud.container_) { pending = nil; dismiss() }.ignoresSafeArea()
            }
        }
    }

    private func create() {
        working = true; error = ""
        Task {
            defer { working = false }
            do { pending = try await cloud.createShare(level: level, label: label.trimmingCharacters(in: .whitespaces), live: live, only: only) }
            catch { let code = (error as? CKError).map { " (CloudKit \($0.code.rawValue))" } ?? ""; self.error = "Could not create the invitation: \(error.localizedDescription)\(code)" }
        }
    }
}

struct ShareBox: Identifiable { let share: CKShare; var id: String { share.recordID.recordName } }
