// Legacy build entry point. Restore only the approved V7 asset, never redraw it.
import Foundation

let source = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("AppIcon.icns")
let output = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? source.path)
let original = try Data(contentsOf: source)
if output.standardizedFileURL != source.standardizedFileURL {
    try original.write(to: output, options: .atomic)
}
