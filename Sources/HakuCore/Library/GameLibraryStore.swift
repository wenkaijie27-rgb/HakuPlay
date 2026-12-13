import Foundation

public struct LibraryState: Codable, Sendable, Hashable {
    public var games: [GameEntry]
    public var customRuntimePaths: [String: String]

    public init(games: [GameEntry] = [], customRuntimePaths: [String: String] = [:]) {
        self.games = games
        self.customRuntimePaths = customRuntimePaths
    }
}

public actor GameLibraryStore {
    public let baseDirectoryURL: URL
    private let libraryFileURL: URL
    private var state: LibraryState

    public init(baseDirectoryURL: URL? = nil) {
        let root: URL
        if let baseDirectoryURL {
            root = baseDirectoryURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
            root = appSupport.appendingPathComponent("HakuPlay", isDirectory: true)
        }
        self.baseDirectoryURL = root
        self.libraryFileURL = root.appendingPathComponent("library.json")
        self.state = Self.loadState(from: libraryFileURL)
    }

    public func games() -> [GameEntry] {
        state.games.sorted { lhs, rhs in
            if lhs.isFavorite != rhs.isFavorite {
                return lhs.isFavorite && !rhs.isFavorite
            }
            let lDate = lhs.lastPlayedAt ?? lhs.addedAt
            let rDate = rhs.lastPlayedAt ?? rhs.addedAt
            return lDate > rDate
        }
    }

    public func addOrUpdate(_ entry: GameEntry) throws {
        if let index = state.games.firstIndex(where: { $0.id == entry.id || $0.rootPath == entry.rootPath }) {
            state.games[index] = entry
        } else {
            state.games.append(entry)
        }
        try persist()
    }

    public func remove(id: UUID) throws {
        state.games.removeAll { $0.id == id }
        try persist()
    }

    public func recordSessionPlayTime(id: UUID, elapsed: TimeInterval) throws {
        guard let index = state.games.firstIndex(where: { $0.id == id }) else { return }
        state.games[index].playTimeSeconds += max(0, elapsed)
        state.games[index].lastPlayedAt = Date()
        try persist()
    }

    public func customRuntimePaths() -> [RuntimeBackend: String] {
        var result: [RuntimeBackend: String] = [:]
        for (key, value) in state.customRuntimePaths {
            if let backend = RuntimeBackend(rawValue: key) {
                result[backend] = value
            }
        }
        return result
    }

    public func setCustomRuntimePath(_ path: String?, for backend: RuntimeBackend) throws {
        if let path, !path.isEmpty {
            state.customRuntimePaths[backend.rawValue] = path
        } else {
            state.customRuntimePaths.removeValue(forKey: backend.rawValue)
        }
        try persist()
    }

    private func persist() throws {
        try FileManager.default.createDirectory(at: baseDirectoryURL, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(state)
        try data.write(to: libraryFileURL, options: .atomic)
    }

    private static func loadState(from url: URL) -> LibraryState {
        guard FileManager.default.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url) else {
            return LibraryState()
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode(LibraryState.self, from: data)) ?? LibraryState()
    }
}
