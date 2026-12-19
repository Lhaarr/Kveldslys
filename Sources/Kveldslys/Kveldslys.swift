import SwiftUI
import Filter

struct Settings: Codable {
    var solar: Bool?
    var place: Place?
    var enabled = false
    var scheduled = false
    var start = 20 * 60
    var end = 7 * 60
    var warmth = 3400.0
    var brightness = 85.0

    static func load(data: Data?, arguments: [String]) -> Settings {
        var settings = data.flatMap { try? JSONDecoder().decode(Settings.self, from: $0) } ?? Settings()
        if arguments.contains("--login") { settings.enabled = false }
        return settings
    }
}

@MainActor final class Model: NSObject, ObservableObject {
    static let shared = Model()
    private let displays = Displays()
    private let hardware = Hardware()
    @Published var antiDither = CommandLine.arguments.contains("--resume-anti-dither") { didSet { refresh() } }
    @Published var fixedLight = false { didSet { refresh(force: true) } }
    @Published var ditherFailed = false
    @Published private(set) var lightMode = BacklightMode.off
    @Published var lightFailed = false
    var hasError: Bool { failed || ditherFailed || lightFailed }
    @Published var settings = Settings.load(
        data: UserDefaults.standard.data(forKey: "settings"), arguments: CommandLine.arguments
    ) {
        didSet {
            UserDefaults.standard.set(try? JSONEncoder().encode(settings), forKey: "settings")
            refresh()
        }
    }
    let location = Location()
    @Published var notice = ""
    @Published var shortcutError = false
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
        let strength: Double
        if !s.enabled { strength = 0 }
        else if !s.scheduled { strength = 1 }
        else if s.solar == true { strength = s.place?.strength(at: Date()) ?? 0 }
        else { strength = inSchedule(minute, start: s.start, end: s.end) ? 1 : 0 }
        let on = strength > 0
        let tint = on ? Tint(s.warmth, s.brightness).faded(strength) : .neutral
        // Lower the backlight before lifting the software filter.
        let mode = BacklightMode(requested: fixedLight, filterActive: on,
                                 onAC: fixedLight && on && Power.onAC)
        if lightMode != mode { lightMode = mode }
        let lock = mode == .fixed
        var lightError = !lock && !hardware.holdBrightness(false)
        let error = !displays.apply(tint, force: force)
        if lock {
            let applied = hardware.holdBrightness(!error)
            lightError = error || !applied
        }
        let ditherError = !hardware.suppressDither(on && antiDither)
        if lightFailed != lightError { lightFailed = lightError }
        if ditherFailed != ditherError { ditherFailed = ditherError }
        if failed != error { failed = error }
        if active != on { active = on }
    }

    func restore() {
        _ = hardware.holdBrightness(false)
        _ = hardware.suppressDither(false)
        _ = displays.apply(.neutral, force: true)
    }
}

final class Delegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        Power.observe()
        Model.shared.shortcutError = !Shortcuts.install()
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
        MenuBarExtra("Kveldslys", systemImage: model.hasError ? "exclamationmark.triangle" :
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

    @State private var expanded = false
    @State private var confirmLight = false
    private let cities = [Place("Oslo",59.91,10.75), Place("Stavanger",58.97,5.73),
                          Place("Bergen",60.39,5.32), Place("Trondheim",63.43,10.4),
                          Place("Tromsø",69.65,18.96), Place("Kristiansand",58.15,8)]
    private let colors: [Color] = [.cyan,.blue,.yellow,.orange,Color(red:1,green:0.38,blue:0.09),.red,
                                    Color(red:0.66,green:0.07,blue:0.08)]
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Kveldslys").font(.title2.bold())
                Spacer()
                Toggle("Aktiver", isOn: $model.settings.enabled).labelsHidden().toggleStyle(.switch)
            }
            if model.ditherFailed {
                Text("Kunne ikke bekrefte dithering på alle skjermkontrollerne.").font(.caption).foregroundStyle(.orange)
            }
            if model.lightFailed {
                Text("Kunne ikke bekrefte baklyset. Sjekk lysstyrken i macOS.").font(.caption).foregroundStyle(.orange)
            }
            if model.failed {
                Button("Skjermfeil · Prøv igjen") { model.reapply() }
            }
            control("Varme", "\(Int(model.settings.warmth)) K", Binding(
                get: { 7000 - model.settings.warmth }, set: { model.settings.warmth = 7000 - $0 }),
                500...6500, 50, [.cyan, .yellow, .orange, .red])
            control("Lysstyrke", "\(Int(model.settings.brightness)) %", $model.settings.brightness,
                    15...100, 1, [.gray, .white])
            HStack(spacing: 7) {
                ForEach(Tint.presets.indices, id: \.self) { index in
                    let (name, tint) = Tint.presets[index]
                    let selected = tint == Tint(model.settings.warmth, model.settings.brightness)
                    Button {
                        var s = model.settings
                        s.warmth = tint.kelvin
                        s.brightness = tint.brightness
                        model.settings = s
                    } label: {
                        RoundedRectangle(cornerRadius: 9).fill(colors[index].gradient)
                            .frame(height: 37)
                            .overlay { if selected { Image(systemName: "checkmark").bold().shadow(radius: 2) } }
                    }.buttonStyle(.plain).help("\(name) · \(Int(tint.kelvin)) K · \(Int(tint.brightness)) %")
                        .accessibilityLabel(name)
                }
            }
            if expanded { options }
            if model.lightMode == .paused && !model.lightFailed {
                Label("Fast baklys på pause · Venter på lader", systemImage: "battery.50")
                    .font(.caption).foregroundStyle(.secondary)
            } else if model.lightMode == .fixed && !model.lightFailed {
                Label("Fast baklys · 100 %", systemImage: "sun.max.fill")
                    .font(.caption).foregroundStyle(.orange)
            }
            HStack {
                Text(statusText).foregroundStyle(.secondary)
                Spacer()
                Button("Avslutt") { NSApp.terminate(nil) }.keyboardShortcut("q").foregroundStyle(.secondary)
                Button { expanded.toggle() } label: {
                    Image(systemName: "gearshape.fill").foregroundStyle(.orange)
                        .frame(width: 30, height: 30).background(.orange.opacity(0.16), in: Circle())
                }.help("Innstillinger").accessibilityLabel("Innstillinger")
            }.buttonStyle(.plain)
        }
        .padding(20).frame(width: 356)
        .background(LinearGradient(colors: [Color(white:0.14), Color(white:0.09),
            Color(red:0.23, green:0.15, blue:0.09)], startPoint:.topLeading, endPoint:.bottomTrailing))
        .tint(.orange).environment(\.colorScheme, .dark)
    }

    func control(_ title: String, _ value: String, _ binding: Binding<Double>,
                 _ range: ClosedRange<Double>, _ step: Double, _ colors: [Color]) -> some View {
        VStack(spacing: 6) {
            HStack { Text(title); Spacer(); Text(value).monospacedDigit() }.foregroundStyle(.secondary)
            GeometryReader { geo in
                let width = max(1, geo.size.width - 26)
                let span = range.upperBound - range.lowerBound
                let x = width * (binding.wrappedValue - range.lowerBound) / span
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.17)).frame(height: 6)
                    Capsule().fill(LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing))
                        .frame(height: 6).mask(alignment: .leading) { Rectangle().frame(width: x+13) }
                    Capsule().fill(.white).frame(width: 26, height: 18).shadow(color: colors.last!.opacity(0.5), radius: 6).offset(x: x)
                }.frame(height: 22).contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                        let fraction = max(0, min(1, (drag.location.x-13)/width))
                        binding.wrappedValue = range.lowerBound + (fraction*span/step).rounded()*step
                    })
            }.frame(height: 22)
                .accessibilityRepresentation { Slider(value: binding, in: range, step: step) { Text(title) }.accessibilityValue(value) }
        }
    }

    @ViewBuilder var options: some View {
        Divider()
        Picker("Tidsplan", selection: Binding(get: {
            !model.settings.scheduled ? 0 : model.settings.solar == true ? 2 : 1
        }, set: { mode in
            var s = model.settings
            s.scheduled = mode != 0
            s.solar = mode == 2
            model.settings = s
        })) {
            Text("Manuell").tag(0)
            Text("Klokke").tag(1)
            Text("Sol").tag(2)
        }.pickerStyle(.segmented).labelsHidden()
        if model.settings.scheduled {
            if model.settings.solar == true {
                Menu(model.settings.place?.name ?? "Velg sted") {
                    Button("Hent min posisjon") { model.location.request() }
                    Divider()
                    ForEach(cities, id: \.name) { city in
                        Button(city.name) {
                            model.settings.place = city
                            model.notice = ""
                        }
                    }
                }
                Text(model.notice.isEmpty ? "Gradvis varmere fra solnedgang og lysere ved daggry." : model.notice)
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            } else {
                HStack {
                    DatePicker("Fra", selection: clock($model.settings.start), displayedComponents: .hourAndMinute)
                    Spacer()
                    DatePicker("Til", selection: clock($model.settings.end), displayedComponents: .hourAndMinute)
                }
                if model.settings.start == model.settings.end { Text("Hele døgnet").font(.caption) }
            }
        }
        Divider()
        VStack(alignment: .leading, spacing: 7) {
            Toggle("Anti-dithering", isOn: $model.antiDither)
            Toggle("Fast baklys på 100 % med lader", isOn: Binding(get: { model.fixedLight }, set: { on in
                if on { confirmLight = true } else { model.fixedLight = false }
            }))
            .alert("Bruke full maskinvarelysstyrke?", isPresented: $confirmLight) {
                Button("Avbryt", role: .cancel) {}
                Button("Bruk fast baklys") { model.fixedLight = true }
            } message: {
                Text("Når Mac-en går på strøm fra laderen, kan skjermen bli mye lysere og bruke mer strøm. På batteri gjenopprettes tidligere lysstyrke. Fast baklys slås på igjen når du kobler til laderen. Dim med appens skyveknapp. PWM-flimmer kan fortsatt forekomme.")
            }
            Text("Følger filteret til du avslutter appen. Fast baklys kan ikke garantere flimmerfri skjerm.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }.toggleStyle(.switch).controlSize(.small)
        Text("⌃⌥⌘ + K   Av/på     ← →   Varme     ↑ ↓   Lys").font(.caption)
        if model.shortcutError { Text("En eller flere snarveier er i bruk.").font(.caption) }
    }
}
