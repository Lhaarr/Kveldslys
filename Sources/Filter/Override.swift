/// Save before the first write, verify by reading back, and retain failed restores.
public struct DeviceOverride<Value> {
    public private(set) var original: Value?
    public init(original: Value? = nil) { self.original = original }

    public mutating func reconcile(target: Value?, read: () -> Value?, write: (Value) -> Bool,
                                   matches: (Value, Value) -> Bool, save: (Value?) -> Void) -> Bool {
        guard let desired = target ?? original else { return true }
        guard let current = read() else { return false }
        if target != nil && original == nil {
            original = current
            save(current)
        }
        if !matches(current, desired) {
            guard write(desired), let actual = read(), matches(actual, desired) else { return false }
        }
        if target == nil {
            original = nil
            save(nil)
        }
        return true
    }
}
