import Foundation

/// Remembers the next file-name counter per prefix and the user's default prefix.
struct NefNaming {
    static let fallbackPrefix = "SK9"
    var defaults: UserDefaults = .standard

    var defaultPrefix: String {
        get {
            let stored = defaults.string(forKey: PreferenceKeys.nefDefaultPrefix) ?? ""
            let clean = Self.sanitize(stored)
            return clean.isEmpty ? Self.fallbackPrefix : clean
        }
        nonmutating set { defaults.set(Self.sanitize(newValue), forKey: PreferenceKeys.nefDefaultPrefix) }
    }

    /// Next counter to use for `prefix` (0 if the prefix has not been used).
    func nextCounter(for prefix: String) -> Int {
        (defaults.dictionary(forKey: PreferenceKeys.nefCounters) as? [String: Int])?[prefix] ?? 0
    }

    func record(prefix: String, next: Int) {
        var all = (defaults.dictionary(forKey: PreferenceKeys.nefCounters) as? [String: Int]) ?? [:]
        all[prefix] = max(next, 0)
        defaults.set(all, forKey: PreferenceKeys.nefCounters)
    }

    /// Keeps letters, digits, dash and underscore so the prefix is always a safe file name part.
    static func sanitize(_ raw: String) -> String {
        String(raw.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) || $0 == "-" || $0 == "_" })
    }

    static func fileName(prefix: String, counter: Int) -> String {
        String(format: "%@_%04d.NEF", prefix, counter)
    }
}
