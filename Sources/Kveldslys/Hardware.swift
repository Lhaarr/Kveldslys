import AppKit
import Filter
import IOKit

// DisplayServices is private. Resolve at runtime so the app still works without it.
private final class Backlight {
    typealias Get = @convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32
    typealias SetLevel = @convention(c) (UInt32, Float) -> Int32
    let get: Get
    let set: SetLevel
    private let library: UnsafeMutableRawPointer

    init?() {
        guard let handle = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY) else { return nil }
        guard let read = dlsym(handle, "DisplayServicesGetBrightness"),
              let write = dlsym(handle, "DisplayServicesSetBrightness") else {
            dlclose(handle)
            return nil
        }
        library = handle
        get = unsafeBitCast(read, to: Get.self)
        set = unsafeBitCast(write, to: SetLevel.self)
    }

    deinit { dlclose(library) }

    func level(_ id: CGDirectDisplayID) -> Float? {
        var result: Float = 0
        guard get(id, &result) == 0, (0...1).contains(result) else { return nil }
        return result
    }
}

@MainActor final class Hardware {
    private let backlight = Backlight()
    private let defaults = UserDefaults.standard
    private var brightness: DeviceOverride<Float>
    private var dither: [String: Bool]
    private let brightnessKey = "restoreBrightness"
    private let ditherKey = "restoreDither"

    init() {
        // Registry IDs are valid only for this boot.
        var boot = timeval()
        var size = MemoryLayout<timeval>.size
        if sysctlbyname("kern.boottime", &boot, &size, nil, 0) == 0 {
            if defaults.integer(forKey: "hardwareBoot") != boot.tv_sec {
                defaults.removeObject(forKey: brightnessKey)
                defaults.removeObject(forKey: ditherKey)
            }
            defaults.set(boot.tv_sec, forKey: "hardwareBoot")
        }
        brightness = DeviceOverride(original: defaults.object(forKey: brightnessKey) as? Float)
        dither = defaults.dictionary(forKey: ditherKey) as? [String: Bool] ?? [:]
    }

    func holdBrightness(_ enabled: Bool) -> Bool {
        if !enabled && brightness.original == nil { return true }
        guard let backlight, let id = Displays.active.first(where: { CGDisplayIsBuiltin($0) != 0 }),
              CGDisplayIsAsleep(id) == 0 else { return false }
        return brightness.reconcile(target: enabled ? 1 : nil, read: { backlight.level(id) },
            write: { backlight.set(id, $0) == 0 }, matches: { abs($0 - $1) < 0.005 },
            save: { [defaults, brightnessKey] in defaults.set($0, forKey: brightnessKey) })
    }

    func suppressDither(_ enabled: Bool) -> Bool {
        if !enabled && dither.isEmpty { return true }
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault,
            IOServiceMatching("IOMobileFramebufferShim"), &iterator) == KERN_SUCCESS else { return false }
        defer { IOObjectRelease(iterator) }
        var found = false
        var success = true
        let property = "enableDither" as CFString
        while case let entry = IOIteratorNext(iterator), entry != 0 {
            defer { IOObjectRelease(entry) }
            var id: UInt64 = 0
            guard IORegistryEntryGetRegistryEntryID(entry, &id) == KERN_SUCCESS else {
                success = false
                continue
            }
            let key = String(id)
            found = true
            var state = DeviceOverride(original: dither[key])
            let ok = state.reconcile(target: enabled ? false : nil, read: {
                IORegistryEntryCreateCFProperty(entry, property, kCFAllocatorDefault, 0)?
                    .takeRetainedValue() as? Bool
            }, write: { value in
                IORegistryEntrySetCFProperty(entry, property, value as CFBoolean) == KERN_SUCCESS
            }, matches: ==, save: { original in
                dither[key] = original
                defaults.set(dither, forKey: ditherKey)
            })
            if !ok { success = false }
        }
        return success && (enabled ? found : dither.isEmpty)
    }
}
