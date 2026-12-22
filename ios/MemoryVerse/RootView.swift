import SwiftUI

struct RootView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var showSettings = false
    @ObservedObject private var game = GameEngine.shared

    var body: some View {
        TabView(selection: $model.tab) {
            screen(HandView()).tabItem { Label("Hand", systemImage: "rectangle.stack") }.tag(AppTab.hand)
            screen(BoxView()).tabItem { Label("Box", systemImage: "archivebox") }.tag(AppTab.box)
            screen(LibraryView(), header: !model.libraryDeep).tabItem { Label("Library", systemImage: "books.vertical") }.tag(AppTab.library)
            screen(FamilyView(section: .share)).tabItem { Label("Share", systemImage: "person.2") }.tag(AppTab.share)
            screen(FamilyView(section: .games)).tabItem { Label("Games", systemImage: "gamecontroller") }.tag(AppTab.games)
        }
        .tint(Theme.accent)
        .sheet(isPresented: $showSettings) { SettingsView() }
        .fullScreenCover(isPresented: $model.gameHostOpen) { GameHostView() }
        .safeAreaInset(edge: .top, spacing: 0) {
            if game.hosting && !model.gameHostOpen {
                Button { model.gameHostOpen = true } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "tv.fill")
                        Text("Family game running on the TV").font(.footnote.weight(.semibold))
                        Spacer()
                        Text("Back to the game").font(.footnote.weight(.bold))
                    }
                    .foregroundStyle(Theme.onAccent).padding(.horizontal, 16).frame(minHeight: 40).background(Theme.accent)
                }
                .buttonStyle(.plain)
            }
        }
        .onChange(of: scenePhase) { _, phase in if phase == .active { model.refresh() } }
        .onOpenURL { url in
            if url.isFileURL { model.pendingImport = [url]; model.tab = .library }
            else if let tab = AppTab(rawValue: url.host ?? "") { model.tab = tab }
        }
        .preferredColorScheme(model.state.settings.appearance == .light ? .light : model.state.settings.appearance == .dark ? .dark : nil)
    }

    private func screen<V: View>(_ view: V, header: Bool = true) -> some View {
        VStack(spacing: 0) {
            if header { HStack {
                HStack(spacing: 8) {
                    Image("BrandMark").resizable().frame(width: 30, height: 30).clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    (Text("Memory").font(.system(size: 22, weight: .semibold, design: .serif)) +
                     Text("Verse").font(.system(size: 22, weight: .medium, design: .serif).italic()))
                        .foregroundStyle(Theme.ink)
                }
                .accessibilityElement(children: .combine).accessibilityLabel("MemoryVerse")
                Spacer()
                Button { showSettings = true } label: {
                    Text(initials).font(.footnote.weight(.bold)).frame(width: 40, height: 40)
                        .foregroundStyle(Theme.onAccent).background(Theme.accent, in: Circle())
                }
                .accessibilityLabel("Profile and settings, current profile \(model.profile.name)")
            }
            .padding(.horizontal, 18).padding(.vertical, 6).background(Theme.bg) }
            view
        }
        .background(Theme.bg)
    }

    private var initials: String {
        model.profile.name.split(separator: " ").prefix(2).compactMap { $0.first.map(String.init) }.joined().uppercased()
    }
}
