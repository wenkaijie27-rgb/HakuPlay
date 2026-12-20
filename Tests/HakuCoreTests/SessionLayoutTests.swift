import Foundation
import Testing
@testable import HakuCore

@MainActor @Test func sessionLayoutMigrationAndBackup() throws {
    let key = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName:key))
    defer { defaults.removePersistentDomain(forName:key) }
    let settings = AppSettings(defaults: defaults)
    settings.showSessionBarCPU = true
    settings.showSessionBarAudio = false
    let legacy = settings.makeSnapshot()
    #expect(settings.resolvedSessionBar.items.contains("cpu"))
    #expect(!settings.resolvedSessionBar.items.contains("audio"))
    settings.sessionBarLayout = SessionLayout([])
    settings.sessionPopupLayout = .monitor
    let saved = AppSettings(defaults:defaults)
    #expect(saved.resolvedSessionBar.items.isEmpty)
    #expect(saved.sessionPopupLayout == .monitor)
    let encoded = try JSONEncoder().encode(settings.makeSnapshot())
    settings.applySnapshot(legacy)
    #expect(settings.sessionPopupLayout == nil)
    #expect(settings.resolvedSessionBar.items.contains("cpu"))
    settings.applySnapshot(try JSONDecoder().decode(HakuPlaySettingsSnapshot.self, from:encoded))
    #expect(settings.resolvedSessionBar.items.isEmpty)
    #expect(settings.sessionPopupLayout == .monitor)
    let value = try JSONDecoder().decode(SessionLayout.self, from: Data(#"{"items":["fps","unknown","fps","title"]}"#.utf8))
    #expect(value.items == ["fps","title"])
}
