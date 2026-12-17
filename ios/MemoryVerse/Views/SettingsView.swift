import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var newName = ""
    @State private var renaming = ""
    @State private var deniedNote = false
    @ObservedObject private var cloud = CloudSync.shared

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
                                    Text("\(p.cards.count) verses" + (p.isExample ? " · Example" : "")).font(.footnote).foregroundStyle(.secondary)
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
                Section("Daily reminder") {
                    Toggle("Remind me to practice", isOn: Binding(get: { model.state.settings.reminderEnabled }, set: { on in
                        if on { Task { let ok = await Reminders.requestPermission(); model.state.settings.reminderEnabled = ok; deniedNote = !ok } }
                        else { model.state.settings.reminderEnabled = false; deniedNote = false }
                    }))
                    if model.state.settings.reminderEnabled {
                        DatePicker("Time", selection: Binding(
                            get: { Calendar.current.date(bySettingHour: model.state.settings.reminderMinutes / 60, minute: model.state.settings.reminderMinutes % 60, second: 0, of: Date()) ?? Date() },
                            set: { let c = Calendar.current.dateComponents([.hour, .minute], from: $0); model.state.settings.reminderMinutes = (c.hour ?? 9) * 60 + (c.minute ?? 0) }),
                            displayedComponents: .hourAndMinute)
                        Text("Only days with cards due get a reminder, and today’s is skipped once your hand is complete.").font(.footnote).foregroundStyle(.secondary)
                    }
                    if deniedNote { Text("Notifications are turned off for MemoryVerse. Turn them on in the Settings app.").font(.footnote).foregroundStyle(.red) }
                }
                Section("iCloud") {
                    HStack { Text(cloud.status.text).font(.footnote); Spacer(); Button("Sync now") { Task { await cloud.syncNow() } } }
                    if let last = cloud.lastSync { Text("Last synced \(last.formatted(date: .omitted, time: .shortened))").font(.footnote).foregroundStyle(.secondary) }
                }
                Section("Example box") {
                    if model.hasExampleBox {
                        if model.profile.isExample {
                            Button("Go back to my verses") { if let me = model.state.profiles.first(where: { !$0.isExample }) { model.switchTo(me.id) }; dismiss() }
                        } else {
                            Button("Look at the example box") { if let ex = model.state.profiles.first(where: \.isExample) { model.switchTo(ex.id) }; dismiss() }
                        }
                        Button("Delete the example box", role: .destructive) { model.removeExampleBox() }
                    } else {
                        Button("Add an example box") { Task { await model.addExampleBox() } }
                    }
                    Text("A separate box with a year of simulated practice, so you can see how the Hand and Box fill up. It never touches your own verses, and it isn't synced, shared or used in the family game.").font(.footnote).foregroundStyle(.secondary)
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
