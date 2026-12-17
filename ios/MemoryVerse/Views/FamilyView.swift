import CloudKit
import SwiftUI

struct FamilyView: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject private var cloud = CloudSync.shared
    @State private var showCreate = false
    @State private var selected: ReceivedShare?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Friends & Family").font(.verse(36, relativeTo: .largeTitle)).foregroundStyle(Theme.ink)
                statusRow
                attic
                mine
            }
            .padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 30)
        }
        .background(Theme.bg)
        .refreshable { await cloud.syncNow() }
        .sheet(isPresented: $showCreate) { CreateShareSheet() }
        .sheet(item: $selected) { SharedDetailView(share: $0) }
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
            ForEach(model.profile.shares) { owned in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(ShareLevel(rawValue: owned.level)?.title ?? owned.level).font(.subheadline.weight(.semibold))
                        Text(owned.label.isEmpty ? "Anyone with the invitation" : "For \(owned.label)" + (owned.live ? " · kept up to date" : ""))
                            .font(.footnote).foregroundStyle(Theme.ink2)
                    }
                    Spacer()
                    Button("Stop", role: .destructive) { Task { await cloud.stopSharing(owned) } }.font(.footnote.weight(.semibold))
                }
                .padding(12).background(Theme.surface, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line))
            }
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
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var cloud = CloudSync.shared
    @State private var level = ShareLevel.week
    @State private var label = ""
    @State private var live = true
    @State private var working = false
    @State private var error = ""
    @State private var pending: CKShare?

    private var count: Int { SharedSnapshot.make(profile: model.profile, level: level, day: model.day).cards.count }

    var body: some View {
        NavigationStack {
            Form {
                Section("What to share") {
                    Picker("Share", selection: $level) { ForEach(ShareLevel.allCases) { Text($0.title).tag($0) } }.pickerStyle(.inline).labelsHidden()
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
            do { pending = try await cloud.createShare(level: level, label: label.trimmingCharacters(in: .whitespaces), live: live) }
            catch { self.error = "Could not create the invitation: \(error.localizedDescription)" }
        }
    }
}

struct ShareBox: Identifiable { let share: CKShare; var id: String { share.recordID.recordName } }
