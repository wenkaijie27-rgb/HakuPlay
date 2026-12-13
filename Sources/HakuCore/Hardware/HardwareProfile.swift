import Foundation

public struct HardwareProfile: Sendable, Hashable {
    public let architecture: String
    public let chipBrand: String
    public let physicalMemoryGB: Int
    public let osVersionString: String
    public let isRosettaInstalled: Bool

    public var isAppleSilicon: Bool {
        architecture == "arm64"
    }

    public var recommendedRuntimeArch: String {
        isAppleSilicon ? "arm64" : "x86_64"
    }

    public var editionLabel: String {
        isAppleSilicon ? "Apple Silicon · macOS 27" : "Intel Lite · macOS 26"
    }

    public init(
        architecture: String,
        chipBrand: String,
        physicalMemoryGB: Int,
        osVersionString: String,
        isRosettaInstalled: Bool = true
    ) {
        self.architecture = architecture
        self.chipBrand = chipBrand
        self.physicalMemoryGB = physicalMemoryGB
        self.osVersionString = osVersionString
        self.isRosettaInstalled = isRosettaInstalled
    }

    public static func current() -> HardwareProfile {
        #if arch(arm64)
        let arch = "arm64"
        #elseif arch(x86_64)
        let arch = "x86_64"
        #else
        let arch = "unknown"
        #endif

        let brand = sysctlString("machdep.cpu.brand_string") ?? (arch == "arm64" ? "Apple Silicon" : "Intel x86_64")
        let memGB = Int(ProcessInfo.processInfo.physicalMemory / (1024 * 1024 * 1024))
        let v = ProcessInfo.processInfo.operatingSystemVersion
        let osStr = "\(v.majorVersion).\(v.minorVersion).\(v.patchVersion)"
        let rosetta = (arch == "arm64") ? FileManager.default.fileExists(atPath: "/Library/Apple/usr/share/rosetta/rosetta") : true
        return HardwareProfile(
            architecture: arch,
            chipBrand: brand,
            physicalMemoryGB: max(1, memGB),
            osVersionString: osStr,
            isRosettaInstalled: rosetta
        )
    }

    private static func sysctlString(_ name: String) -> String? {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buf = [CChar](repeating: 0, count: size)
        guard sysctlbyname(name, &buf, &size, nil, 0) == 0 else { return nil }
        let bytes = buf.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
        return String(decoding: bytes, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
