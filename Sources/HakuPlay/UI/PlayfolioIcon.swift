import AppKit
import HakuCore
import SwiftUI

struct PlayfolioIcon: View {
    @Environment(\.colorScheme) private var scheme
    let size: CGFloat

    private static let light = load("AppIcon")
    private static let dark = load("AppIconNight")

    private static func load(_ name: String) -> NSImage? {
        let url = Bundle.main.url(forResource: name, withExtension: "icns")
            ?? URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
                .appendingPathComponent("Resources/\(name).icns")
        return NSImage(contentsOf: url)
    }

    var body: some View {
        Image(nsImage: (scheme == .dark ? Self.dark : Self.light) ?? NSApp.applicationIconImage)
            .resizable().interpolation(.high).scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
