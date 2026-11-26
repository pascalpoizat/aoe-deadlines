import SwiftUI
import WidgetKit

@MainActor
final class Model: ObservableObject {
    @Published var deadlines: [Deadline] = DeadlineStore.load()
    @Published var error: String?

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
    func remove(_ d: Deadline) { deadlines.removeAll { $0.id == d.id }; persist() }
}

struct AddForm: View {
    @ObservedObject var model: Model
    @State private var title = ""
    @State private var day = Date()
    @State private var hour = 23
    @State private var minute = 59

    var body: some View {
        Form {
            TextField("Name", text: $title)
            DatePicker("Date (AoE)", selection: $day, displayedComponents: .date)
            HStack {
                Picker("Hour", selection: $hour) { ForEach(0..<24, id: \.self) { Text(String(format: "%02d", $0)) } }
                Picker("Min", selection: $minute) { ForEach([0, 15, 30, 45, 59], id: \.self) { Text(String(format: "%02d", $0)) } }
            }
            Button("Add") {
                // Interpret the picked calendar day as-is (not converted between time zones).
                let c = Calendar.current.dateComponents([.year, .month, .day], from: day)
                model.add(Deadline(title: title.isEmpty ? "Deadline" : title,
                                   year: c.year!, month: c.month!, day: c.day!,
                                   hour: hour, minute: minute))
                title = ""
            }
            .keyboardShortcut(.defaultAction)
        }
        .padding()
    }
}

struct ContentView: View {
    @StateObject var model = Model()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TimelineView(.periodic(from: .now, by: 30)) { ctx in
                List {
                    ForEach(model.deadlines) { d in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(d.title).font(.headline)
                                Text("\(d.aoeLabel)  ·  local: \(d.localLabel)")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(Remaining.text(until: d.instant, from: ctx.date))
                                .font(.system(.title3, design: .rounded).weight(.bold))
                            Button(role: .destructive) { model.remove(d) } label: {
                                Image(systemName: "trash")
                            }.buttonStyle(.borderless)
                        }
                    }
                }
            }
            Divider()
            AddForm(model: model)
            if let e = model.error { Text(e).foregroundStyle(.red).padding(.horizontal) }
        }
        .frame(minWidth: 520, minHeight: 420)
    }
}

@main
struct AoEApp: App {
    var body: some Scene {
        WindowGroup("AoE Deadlines") { ContentView() }
            .windowResizability(.contentMinSize)
    }
}
