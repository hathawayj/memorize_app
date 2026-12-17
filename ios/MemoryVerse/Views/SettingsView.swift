import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var newName = ""
    @State private var renaming = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Profiles on this device") {
                    ForEach(model.state.profiles) { p in
                        Button {
                            model.switchTo(p.id); dismiss()
                        } label: {
                            HStack {
                                Text(initials(p.name)).font(.footnote.weight(.bold)).frame(width: 34, height: 34)
                                    .foregroundStyle(Theme.onAccent).background(Theme.accent, in: Circle())
                                VStack(alignment: .leading) {
                                    Text(p.name).foregroundStyle(.primary)
                                    Text("\(p.cards.count) verses").font(.footnote).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if p.id == model.state.activeID { Image(systemName: "checkmark").foregroundStyle(Theme.accent) }
                            }
                        }
                    }
                    HStack {
                        TextField("New profile", text: $newName)
                        Button("Add") { let n = newName.trimmingCharacters(in: .whitespaces); if !n.isEmpty { model.addProfile(n); newName = ""; dismiss() } }
                            .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
                Section("Rename current profile") {
                    HStack {
                        TextField("Name", text: $renaming)
                        Button("Save") { let n = renaming.trimmingCharacters(in: .whitespaces); if !n.isEmpty { model.rename(n) } }
                    }
                }
                Section("Appearance") {
                    Picker("Appearance", selection: Binding(get: { model.state.settings.appearance }, set: { model.state.settings.appearance = $0 })) {
                        Text("Match my device").tag(AppSettings.Appearance.system)
                        Text("Light").tag(AppSettings.Appearance.light)
                        Text("Dark").tag(AppSettings.Appearance.dark)
                    }
                    Text("Text follows your iPhone’s Text Size setting.").font(.footnote).foregroundStyle(.secondary)
                }
                Section("Sample data") {
                    Button("Load a year of sample history") { Task { await model.loadSampleHistory(); dismiss() } }
                    Text("Replaces the current profile’s cards with simulated practice so you can see a full box.").font(.footnote).foregroundStyle(.secondary)
                }
                Section("About") {
                    Text("MemoryVerse · Scripture memory for families").font(.footnote)
                    Text("Scripture text is public domain. Sorts Mill Goudy is licensed under the SIL Open Font License.").font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Profile & settings").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .onAppear { renaming = model.profile.name }
        }
    }

    private func initials(_ name: String) -> String {
        name.split(separator: " ").prefix(2).compactMap { $0.first.map(String.init) }.joined().uppercased()
    }
}
