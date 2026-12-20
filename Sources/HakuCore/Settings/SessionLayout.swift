import Foundation

public struct SessionLayout: Codable, Equatable, Sendable {
    public static let fields = ["status","title","engine","duration","gap","logs","fps","memory","cpu","audio","speed","display","stop"]
    public var items: [String]
    public var compact: Bool

    public init(_ items: [String], compact: Bool = false) {
        var seen = Set<String>()
        self.items = items.filter { Self.fields.contains($0) && seen.insert($0).inserted }
        self.compact = compact
    }

    public static let bar = SessionLayout(fields.filter { !["cpu","duration"].contains($0) })
    public static let popup = SessionLayout(["title","gap","fps","audio","display"], compact: true)
    public static let minimal = SessionLayout(["title","gap","audio"], compact: true)
    public static let monitor = SessionLayout(["title","gap","fps","memory","cpu","duration"], compact: true)

    enum CodingKeys: CodingKey { case items, compact }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(try c.decodeIfPresent([String].self, forKey: .items) ?? Self.bar.items,
                  compact: try c.decodeIfPresent(Bool.self, forKey: .compact) ?? false)
    }
}

extension AppSettings {
    public var resolvedSessionBar: SessionLayout {
        if let sessionBarLayout { return sessionBarLayout }
        let legacy = ["logs": showSessionBarLogs, "fps": showSessionBarFPS, "memory": showSessionBarMemory,
                      "cpu": showSessionBarCPU, "audio": showSessionBarAudio, "speed": showSessionBarSpeed,
                      "display": showSessionBarUpscale, "duration": false]
        return SessionLayout(SessionLayout.fields.filter { legacy[$0] ?? true })
    }
}
