import Foundation

/// Thread-safe, pure in-memory `UserDefaults` subclass used by headless screenshot and UI OCR runners
/// so ephemeral captures never write preference plists into `~/Library/Preferences/`.
final class EphemeralUserDefaults: UserDefaults {
    private let lock = NSLock()
    private var storage: [String: Any] = [:]

    override func object(forKey defaultName: String) -> Any? {
        lock.lock()
        defer { lock.unlock() }
        return storage[defaultName]
    }

    override func data(forKey defaultName: String) -> Data? {
        lock.lock()
        defer { lock.unlock() }
        return storage[defaultName] as? Data
    }

    override func set(_ value: Any?, forKey defaultName: String) {
        lock.lock()
        defer { lock.unlock() }
        storage[defaultName] = value
    }

    override func removeObject(forKey defaultName: String) {
        lock.lock()
        defer { lock.unlock() }
        storage.removeValue(forKey: defaultName)
    }

    override func removePersistentDomain(forName domainName: String) {
        lock.lock()
        defer { lock.unlock() }
        storage.removeAll()
    }
}
