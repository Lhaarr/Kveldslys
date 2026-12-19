import Carbon
import CoreLocation
import Filter

@MainActor final class Location: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var pending = false
    func request() {
        pending = true
        Model.shared.notice = "Henter posisjon …"
        manager.desiredAccuracy = kCLLocationAccuracyThreeKilometers
        manager.delegate = self
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        } else { locate() }
    }
    private func locate() {
        guard pending else { return }
        switch manager.authorizationStatus {
        case .notDetermined: return
        case .denied, .restricted: fail()
        default: manager.requestLocation()
        }
    }
    private func fail() {
        pending = false
        Model.shared.notice = "Fant ikke posisjonen. Velg en by i stedet."
    }
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in self.locate() }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in self.fail() }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let point = locations.last?.coordinate
        Task { @MainActor in
            guard self.pending, let point else { return }
            self.pending = false
            Model.shared.notice = ""
            Model.shared.settings.place = Place("Min posisjon", (point.latitude*10).rounded()/10,
                                                  (point.longitude*10).rounded()/10)
        }
    }
}

@MainActor enum Shortcuts {
    static func install() -> Bool {
        var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let result = InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var key = EventHotKeyID()
            guard let event, GetEventParameter(event, EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &key) == noErr,
                key.signature == 0x4B564C53 else { return OSStatus(eventNotHandledErr) }
            let id = key.id
            Task { @MainActor in
                let model = Model.shared
                switch id {
                case 0: model.settings.enabled.toggle()
                case 1: model.settings.warmth = max(500, model.settings.warmth - 250)
                case 2: model.settings.warmth = min(6500, model.settings.warmth + 250)
                case 3: model.settings.brightness = min(100, model.settings.brightness + 5)
                default: model.settings.brightness = max(15, model.settings.brightness - 5)
                }
            }
            return noErr
        }, 1, &event, nil, nil)
        guard result == noErr else { return false }
        var success = true
        let keys = [kVK_ANSI_K, kVK_LeftArrow, kVK_RightArrow, kVK_UpArrow, kVK_DownArrow]
        for (index, code) in keys.enumerated() {
            var ref: EventHotKeyRef?
            let id = EventHotKeyID(signature: 0x4B564C53, id: UInt32(index))
            if RegisterEventHotKey(UInt32(code), UInt32(controlKey | optionKey | cmdKey),
                                   id, GetApplicationEventTarget(), 0, &ref) != noErr { success = false }
        }
        return success
    }
}
