import SwiftUI
import Filter

struct Settings: Codable {
    var enabled = false
    var scheduled = false
    var start = 20 * 60
    var end = 7 * 60
    var warmth = 3400.0
    var brightness = 85.0
}

@MainActor final class Model: NSObject, ObservableObject {
    static let shared = Model()
    private let displays = Displays()
    @Published var settings = UserDefaults.standard.data(forKey: "settings")
        .flatMap { try? JSONDecoder().decode(Settings.self, from: $0) } ?? Settings() {
        didSet {
            UserDefaults.standard.set(try? JSONEncoder().encode(settings), forKey: "settings")
            refresh()
        }
    }
    @Published var failed = false
    @Published var active = false

    override init() {
        super.init()
        NotificationCenter.default.addObserver(self, selector: #selector(reapply),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(reapply),
            name: NSWorkspace.screensDidWakeNotification, object: nil)
        Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { _ in
            Task { @MainActor in Model.shared.refresh() }
        }
    }

    @objc func reapply() { refresh(force: true) }

    func refresh(force: Bool = false) {
        let time = Calendar.current.dateComponents([.hour,.minute], from: Date())
        let minute = (time.hour ?? 0) * 60 + (time.minute ?? 0)
        let s = settings
        let on = s.enabled && (!s.scheduled || inSchedule(minute, start: s.start, end: s.end))
        let tint = on ? Tint(s.warmth, s.brightness) : .neutral
        let error = !displays.apply(tint, force: force)
        if failed != error { failed = error }
        if active != on { active = on }
    }

    func restore() { _ = displays.apply(.neutral, force: true) }
}

final class Delegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        Model.shared.reapply()
    }
    func applicationWillTerminate(_ notification: Notification) {
        Model.shared.restore()
    }
}

@main struct Kveldslys: App {
    @NSApplicationDelegateAdaptor(Delegate.self) var delegate
    @ObservedObject var model = Model.shared
    var body: some Scene {
        MenuBarExtra("Kveldslys", systemImage: model.failed ? "exclamationmark.triangle" :
                        (model.active ? "sunset.fill" : "sunset")) {
            Panel(model: model)
        }.menuBarExtraStyle(.window)
    }
}

struct Panel: View {
    @ObservedObject var model: Model
    var statusText: String {
        if !model.settings.enabled { return "Av" }
        return model.active ? "Aktiv" : "Venter på tidsplan"
    }

    func clock(_ minutes: Binding<Int>) -> Binding<Date> {
        Binding(get: {
            Calendar.current.date(bySettingHour: minutes.wrappedValue / 60,
                minute: minutes.wrappedValue % 60, second: 0, of: Date()) ?? Date()
        }, set: { date in
            let c = Calendar.current
            minutes.wrappedValue = c.component(.hour, from: date)*60 + c.component(.minute, from: date)
        })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Toggle(isOn: $model.settings.enabled) {
                HStack {
                    Image(systemName: "sunset.fill").font(.title).foregroundStyle(.orange)
                    VStack(alignment: .leading) {
                        Text("Kveldslys").font(.title3.bold())
                        Text(statusText).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                }
            }.toggleStyle(.switch)
            if model.failed {
                Text("Kunne ikke justere alle skjermene.").foregroundStyle(.orange)
                Button("Prøv igjen") { model.reapply() }
            }
            Divider()
            HStack {
                Text("Fargetemperatur")
                Spacer()
                Text("\(Int(model.settings.warmth)) K").monospacedDigit()
            }
            Slider(value: $model.settings.warmth, in: 500...6500, step: 50) {
                Text("Fargetemperatur")
            } minimumValueLabel: {
                Image(systemName: "flame.fill").foregroundStyle(.red)
            } maximumValueLabel: {
                Image(systemName: "sun.max.fill").foregroundStyle(.yellow)
            }.labelsHidden()
            HStack {
                Text("Lysstyrke")
                Spacer()
                Text("\(Int(model.settings.brightness)) %").monospacedDigit()
            }
            Slider(value: $model.settings.brightness, in: 15...100, step: 1) {
                Text("Lysstyrke")
            } minimumValueLabel: {
                Image(systemName: "sun.min")
            } maximumValueLabel: {
                Image(systemName: "sun.max")
            }.labelsHidden()
            Menu {
                ForEach(Tint.presets.indices, id: \.self) { index in
                    let (name, tint) = Tint.presets[index]
                    Button("\(name) · \(Int(tint.kelvin)) K · \(Int(tint.brightness)) %") {
                        var s = model.settings
                        s.warmth = tint.kelvin
                        s.brightness = tint.brightness
                        model.settings = s
                    }
                }
            } label: { Text("Forhåndsvalg") }
            Divider()
            Toggle("Bruk tidsplan", isOn: $model.settings.scheduled)
            if model.settings.scheduled {
                HStack {
                    DatePicker("Fra", selection: clock($model.settings.start), displayedComponents: .hourAndMinute)
                    Spacer()
                    DatePicker("Til", selection: clock($model.settings.end), displayedComponents: .hourAndMinute)
                }
                if model.settings.start == model.settings.end { Text("Hele døgnet").font(.caption) }
            }
            Divider()
            HStack {
                Button("Slå av filter") { model.settings.enabled = false }
                    .disabled(!model.settings.enabled)
                Spacer()
                Button("Avslutt") { NSApp.terminate(nil) }.keyboardShortcut("q")
            }
        }.padding(18).frame(width: 320).tint(.orange)
    }
}
