import Foundation

/// What the home-screen widget shows. The app writes it into the shared App Group container and the
/// widget reads it from there. Both targets compile this file, so the two always agree on the format.
struct TonightSnapshot: Codable, Equatable {
    var planned: Bool          // is there a week yet?
    var title: String          // the next dinner not yet cooked
    var day: String            // "TUE"
    var minutes: Int
    var cost: Double
    var cooked: Int
    var total: Int
    var allDone: Bool
    var updated: Date

    static let empty = TonightSnapshot(planned: false, title: "", day: "", minutes: 0, cost: 0,
                                       cooked: 0, total: 0, allDone: false, updated: .distantPast)

    /// The App Group id, from Info.plist (group.<app bundle id>). Nil where the group isn't available,
    /// such as an unsigned simulator build; then nothing is shared and nothing breaks.
    private static var groupID: String? {
        Bundle.main.object(forInfoDictionaryKey: "RascalAppGroup") as? String
    }

    private static var fileURL: URL? {
        guard let id = groupID,
              let dir = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id) else { return nil }
        return dir.appendingPathComponent("tonight.json")
    }

    static func read() -> TonightSnapshot? {
        guard let url = fileURL, let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(TonightSnapshot.self, from: data)
    }

    func write() {
        guard let url = Self.fileURL, let data = try? JSONEncoder().encode(self) else { return }
        try? data.write(to: url, options: .atomic)
    }
}
