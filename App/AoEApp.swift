import SwiftUI
import WidgetKit

@MainActor
final class Model: ObservableObject {
    @Published var deadlines: [Deadline] = DeadlineStore.load()
    @Published var error: String?
    /// Deadline currently loaded in the form for editing (nil = adding a new one).
    @Published var editing: Deadline?

    func persist() {
        deadlines.sort { $0.instant < $1.instant }
        do {
            try DeadlineStore.save(deadlines)
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            self.error = error.localizedDescription
        }
    }

    func add(_ d: Deadline) { deadlines.append(d); persist() }
    func remove(_ d: Deadline) {
        deadlines.removeAll { $0.id == d.id }
        if editing?.id == d.id { editing = nil }
        persist()
    }
    /// Delete every deadline that is over at `now`.
    func removePast(at now: Date = .now) {
        deadlines.removeAll { $0.instant <= now }
        if let e = editing, e.instant <= now { editing = nil }
        persist()
    }
    func update(_ d: Deadline) {
        if let i = deadlines.firstIndex(where: { $0.id == d.id }) { deadlines[i] = d }
        editing = nil
        persist()
    }
}

struct AddForm: View {
    @ObservedObject var model: Model
    @State private var title = ""
    @State private var day = Date()
    @State private var hour = 23
    @State private var minute = 59

    private var minutes: [Int] {
        let base = [0, 15, 30, 45, 59]
        return base.contains(minute) ? base : (base + [minute]).sorted()
    }

    var body: some View {
        Form {
            TextField("Name", text: $title)
            DatePicker("Date (AoE)", selection: $day, displayedComponents: .date)
            HStack {
                Picker("Hour", selection: $hour) { ForEach(0..<24, id: \.self) { Text(String(format: "%02d", $0)) } }
                Picker("Min", selection: $minute) { ForEach(minutes, id: \.self) { Text(String(format: "%02d", $0)) } }
            }
            HStack {
                Button(model.editing == nil ? "Add" : "Save") { submit() }
                    .keyboardShortcut(.defaultAction)
                if model.editing != nil {
                    Button("Cancel") { model.editing = nil }
                        .keyboardShortcut(.cancelAction)
                }
            }
        }
        .padding()
        .onChange(of: model.editing) { _, d in load(d) }
    }

    private func submit() {
        // Interpret the picked calendar day as-is (not converted between time zones).
        let c = Calendar.current.dateComponents([.year, .month, .day], from: day)
        var d = model.editing ?? Deadline(title: "", year: 0, month: 0, day: 0)
        d.title = title.isEmpty ? "Deadline" : title
        d.year = c.year!; d.month = c.month!; d.day = c.day!
        d.hour = hour; d.minute = minute
        if model.editing == nil { model.add(d) } else { model.update(d) }
        title = ""
    }

    /// Fill the form from a deadline being edited, or reset it when editing ends.
    private func load(_ d: Deadline?) {
        guard let d else { title = ""; return }
        title = d.title
        day = Calendar.current.date(from: DateComponents(year: d.year, month: d.month, day: d.day)) ?? Date()
        hour = d.hour
        minute = d.minute
    }
}

struct ContentView: View {
    @StateObject var model = Model()
    @State private var confirmDeletePast = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TimelineView(.periodic(from: .now, by: 30)) { ctx in
                // Upcoming deadlines soonest first, then past ones most recent first.
                let upcoming = model.deadlines.filter { $0.instant > ctx.date }
                    .sorted { $0.instant < $1.instant }
                let past = model.deadlines.filter { $0.instant <= ctx.date }
                    .sorted { $0.instant > $1.instant }
                List {
                    if !upcoming.isEmpty {
                        Section("Upcoming") {
                            ForEach(upcoming) { row($0, now: ctx.date) }
                        }
                    }
                    if !past.isEmpty {
                        Section {
                            ForEach(past) { row($0, now: ctx.date) }
                        } header: {
                            HStack {
                                Text("Past")
                                Spacer()
                                Button("Delete all past", role: .destructive) { confirmDeletePast = true }
                                    .buttonStyle(.borderless)
                                    .font(.caption)
                            }
                        }
                    }
                }
            }
            Divider()
            AddForm(model: model)
            if let e = model.error { Text(e).foregroundStyle(.red).padding(.horizontal) }
        }
        .frame(minWidth: 520, minHeight: 420)
        .confirmationDialog("Delete all past deadlines?", isPresented: $confirmDeletePast) {
            Button("Delete", role: .destructive) { model.removePast() }
        }
    }

    private func row(_ d: Deadline, now: Date) -> some View {
        HStack {
            VStack(alignment: .leading) {
                Text(d.title).font(.headline)
                Text("\(d.aoeLabel)  ·  local: \(d.localLabel)")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Text(Remaining.text(until: d.instant, from: now))
                .font(.system(.title3, design: .rounded).weight(.bold))
            Button { model.editing = d } label: {
                Image(systemName: "pencil")
            }.buttonStyle(.borderless).help("Edit")
            Button(role: .destructive) { model.remove(d) } label: {
                Image(systemName: "trash")
            }.buttonStyle(.borderless).help("Delete")
        }
        .listRowBackground(model.editing?.id == d.id ? Color.accentColor.opacity(0.15) : nil)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Single-window utility: closing the window quits the app, so launching it
    /// again (Dock, Launchpad, Spotlight) always brings the window back.
    /// The widget keeps working, it only reads the saved deadlines.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@main
struct AoEApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Window("AoE Deadlines", id: "main") { ContentView() }
            .windowResizability(.contentMinSize)
    }
}
