import Foundation
import Observation

public enum AppSignatureStatus: Equatable, Sendable {
    case persistentLocal(identity: String)
    case persistentForeign(identity: String)
    case adHoc
    case developmentRun
    case readOnlyBundle
    case unknown(String)

    public var isPersistent: Bool {
        if case .persistentLocal = self { return true }
        return false
    }

    public func localizedBadge(_ lang: AppLanguage) -> String {
        switch self {
        case .persistentLocal:
            return L10n.t("持久签名已启用 ✓", "Persistent Signing ✓", lang)
        case .persistentForeign:
            return L10n.t("外机持久签名 (建议转本机)", "Signed on Another Mac (Re-sign Recommended)", lang)
        case .adHoc:
            return L10n.t("临时签名 (更新将重置权限)", "Ad-hoc Signed (Resets Permissions on Update)", lang)
        case .developmentRun:
            return L10n.t("开发模式运行 (SwiftPM)", "Development Mode (SwiftPM)", lang)
        case .readOnlyBundle:
            return L10n.t("只读磁盘映像 / 隔离路径", "Read-Only DMG / Translocated", lang)
        case .unknown(let reason):
            return reason.isEmpty ? L10n.t("未检测签名状态", "Signature Unchecked", lang) : reason
        }
    }
}

@MainActor
@Observable
public final class LocalSigningManager {
    public nonisolated static let certificateCommonName = "HakuPlay Local Dev"

    public private(set) var status: AppSignatureStatus = .unknown("")
    public private(set) var isSigning: Bool = false
    public private(set) var statusMessage: String = ""

    public init() {}

    public func refreshSignatureStatus() {
        let bundlePath = Bundle.main.bundlePath
        guard bundlePath.hasSuffix(".app") else {
            status = .developmentRun
            return
        }
        if bundlePath.contains("/AppTranslocation/") || bundlePath.hasPrefix("/Volumes/") {
            status = .readOnlyBundle
            return
        }

        Task { [weak self] in
            let parsed = await Task.detached(priority: .utility) { () -> AppSignatureStatus in
                let result = Self.runProcess(executable: "/usr/bin/codesign", arguments: ["-dvv", bundlePath])
                let authorityStatus = Self.parseCodesignAuthority(from: result.output)
                let bundleHash = Self.extractBundleLeafCertSHA1(appBundlePath: bundlePath)
                let localHashes = Self.findLocalKeychainCertSHA1Hashes()
                return Self.classifySignatureStatus(
                    authorityStatus: authorityStatus,
                    bundleCertSHA1: bundleHash,
                    localKeychainHashes: localHashes
                )
            }.value
            self?.status = parsed
        }
    }

    public func exportSigningIdentityP12(
        to destinationURL: URL,
        passphrase: String,
        language: AppLanguage,
        onFinished: (@MainActor (Bool) -> Void)? = nil
    ) {
        let trimmedPass = passphrase.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedPass.isEmpty else {
            statusMessage = L10n.t("导出失败：请先输入加密密码。", "Export failed: passphrase cannot be empty.", language)
            onFinished?(false)
            return
        }
        guard !isSigning else { return }
        isSigning = true
        statusMessage = L10n.t("正在准备并导出加密签名证书 (.p12)…", "Preparing encrypted signing certificate (.p12)…", language)

        Task { [weak self] in
            guard let self else { return }
            defer { self.isSigning = false }

            let keychainPath = FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Keychains/login.keychain-db")
                .path
            let ensureScript = Self.makeEnsureSigningIdentityScript(keychainPath: keychainPath)
            let ensureRes = await Task.detached(priority: .userInitiated) {
                Self.runProcess(executable: "/bin/bash", arguments: ["-c", ensureScript])
            }.value
            guard ensureRes.code == 0 else {
                let detail = ensureRes.output.trimmingCharacters(in: .whitespacesAndNewlines)
                self.statusMessage = L10n.t(
                    "证书准备失败：\(detail.isEmpty ? "exit \(ensureRes.code)" : detail)",
                    "Certificate preparation failed: \(detail.isEmpty ? "exit \(ensureRes.code)" : detail)",
                    language
                )
                onFinished?(false)
                return
            }

            let exportRes = await Task.detached(priority: .userInitiated) {
                Self.runProcess(
                    executable: "/usr/bin/security",
                    arguments: [
                        "export",
                        "-k", keychainPath,
                        "-t", "identities",
                        "-f", "pkcs12",
                        "-P", trimmedPass,
                        "-o", destinationURL.path
                    ]
                )
            }.value

            if exportRes.code == 0 {
                self.statusMessage = L10n.t(
                    "已导出加密签名证书 (.p12) ✓：可在另一台 Mac 导入以共享持久签名身份。",
                    "Exported encrypted signing certificate (.p12) ✓: import on another Mac to share your persistent signing identity.",
                    language
                )
                onFinished?(true)
            } else {
                let detail = exportRes.output.trimmingCharacters(in: .whitespacesAndNewlines)
                self.statusMessage = L10n.t(
                    "导出 .p12 失败：\(detail.isEmpty ? "exit \(exportRes.code)" : detail)",
                    "Failed to export .p12: \(detail.isEmpty ? "exit \(exportRes.code)" : detail)",
                    language
                )
                onFinished?(false)
            }
        }
    }

    public func importSigningIdentityP12(
        from sourceURL: URL,
        passphrase: String,
        language: AppLanguage,
        onFinished: (@MainActor (Bool) -> Void)? = nil
    ) {
        let trimmedPass = passphrase.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedPass.isEmpty else {
            statusMessage = L10n.t("导入失败：请输入证书密码。", "Import failed: passphrase cannot be empty.", language)
            onFinished?(false)
            return
        }
        guard !isSigning else { return }
        isSigning = true
        statusMessage = L10n.t("正在导入签名证书 (.p12) 并重签应用…", "Importing signing certificate (.p12) and re-signing app…", language)

        Task { [weak self] in
            guard let self else { return }
            defer { self.isSigning = false }

            let keychainPath = FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Keychains/login.keychain-db")
                .path
            let importRes = await Task.detached(priority: .userInitiated) {
                Self.runProcess(
                    executable: "/usr/bin/security",
                    arguments: [
                        "import", sourceURL.path,
                        "-k", keychainPath,
                        "-P", trimmedPass,
                        "-T", "/usr/bin/codesign",
                        "-A"
                    ]
                )
            }.value

            guard importRes.code == 0 else {
                let detail = importRes.output.trimmingCharacters(in: .whitespacesAndNewlines)
                self.statusMessage = L10n.t(
                    "导入 .p12 失败（请核对密码）：\(detail.isEmpty ? "exit \(importRes.code)" : detail)",
                    "Failed to import .p12 (verify passphrase): \(detail.isEmpty ? "exit \(importRes.code)" : detail)",
                    language
                )
                onFinished?(false)
                return
            }

            let ensureScript = Self.makeEnsureSigningIdentityScript(keychainPath: keychainPath)
            let ensureRes = await Task.detached(priority: .userInitiated) {
                Self.runProcess(executable: "/bin/bash", arguments: ["-c", ensureScript])
            }.value
            guard ensureRes.code == 0, let identityHash = Self.extractIdentityHash(from: ensureRes.output) else {
                self.statusMessage = L10n.t(
                    "证书已导入，但未在钥匙串中找到可用的签名身份。",
                    "Certificate imported, but no usable signing identity was found in keychain.",
                    language
                )
                onFinished?(false)
                return
            }

            let bundlePath = Bundle.main.bundlePath
            guard bundlePath.hasSuffix(".app"),
                  !bundlePath.contains("/AppTranslocation/"),
                  !bundlePath.hasPrefix("/Volumes/") else {
                self.statusMessage = L10n.t(
                    "签名证书已导入 ✓（将应用移至 /Applications 后即可自动重签）。",
                    "Signing certificate imported ✓ (move app to /Applications to re-sign).",
                    language
                )
                self.refreshSignatureStatus()
                onFinished?(true)
                return
            }

            let signScript = Self.makeSignAppBundleScript(
                appBundlePath: bundlePath,
                identityHash: identityHash,
                keychainPath: keychainPath
            )
            let fm = FileManager.default
            let macOSDir = (bundlePath as NSString).appendingPathComponent("Contents/MacOS")
            let isWritable = fm.isWritableFile(atPath: bundlePath) && fm.isWritableFile(atPath: macOSDir)
            let ok: Bool
            if isWritable {
                ok = await Task.detached(priority: .userInitiated) {
                    Self.runProcess(executable: "/bin/bash", arguments: ["-c", signScript]).code == 0
                }.value
            } else {
                ok = await Task.detached(priority: .userInitiated) {
                    Self.runAdminShellScript(signScript).code == 0
                }.value
            }

            if ok {
                self.statusMessage = L10n.t(
                    "已导入签名证书并重签当前应用 ✓（多台 Mac 现已共享同一持久签名身份）。",
                    "Imported signing certificate & re-signed app ✓ (both Macs now share the same persistent signing identity).",
                    language
                )
                self.refreshSignatureStatus()
                onFinished?(true)
            } else {
                self.statusMessage = L10n.t(
                    "证书已导入，但重签当前应用失败，请点击「启用本地持久签名」重试。",
                    "Certificate imported, but re-signing failed. Click Enable Persistent Signing to retry.",
                    language
                )
                onFinished?(false)
            }
        }
    }

    public func applyPersistentLocalSignature(
        language: AppLanguage,
        onFinished: (@MainActor (Bool) -> Void)? = nil
    ) {
        guard !isSigning else { return }
        isSigning = true
        statusMessage = L10n.t(
            "正在本机钥匙串生成持久化签名并写入应用…",
            "Generating persistent keychain certificate and signing \(PlayfolioBrand.name)…",
            language
        )

        Task { [weak self] in
            guard let self else { return }
            defer { self.isSigning = false }

            let bundlePath = Bundle.main.bundlePath
            guard bundlePath.hasSuffix(".app") else {
                self.status = .developmentRun
                self.statusMessage = L10n.t(
                    "当前以 SwiftPM 开发模式运行，通过 build-app.sh 打包即自动携带持久化签名。",
                    "Running via SwiftPM; packaged .app bundles built with build-app.sh are automatically signed.",
                    language
                )
                onFinished?(false)
                return
            }

            if bundlePath.contains("/AppTranslocation/") || bundlePath.hasPrefix("/Volumes/") {
                self.status = .readOnlyBundle
                self.statusMessage = L10n.t(
                    "请先将应用拖入「应用程序 (/Applications)」文件夹后再启用持久化签名。",
                    "Move \(PlayfolioBrand.name) into /Applications before enabling persistent local signing.",
                    language
                )
                onFinished?(false)
                return
            }

            let fm = FileManager.default
            let keychainPath = fm.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Keychains/login.keychain-db")
                .path

            // Phase 1: Ensure signing identity in user's login keychain
            let ensureScript = Self.makeEnsureSigningIdentityScript(keychainPath: keychainPath)
            let ensureRes = await Task.detached(priority: .userInitiated) {
                Self.runProcess(executable: "/bin/bash", arguments: ["-c", ensureScript])
            }.value

            guard ensureRes.code == 0,
                  let identityHash = Self.extractIdentityHash(from: ensureRes.output) else {
                let detail = ensureRes.output.trimmingCharacters(in: .whitespacesAndNewlines)
                self.statusMessage = L10n.t(
                    "证书准备失败：\(detail.isEmpty ? "exit \(ensureRes.code)" : detail)",
                    "Signing certificate setup failed: \(detail.isEmpty ? "exit \(ensureRes.code)" : detail)",
                    language
                )
                onFinished?(false)
                return
            }

            // Phase 2: Sign app bundle (escalate only if /Applications requires admin)
            let signScript = Self.makeSignAppBundleScript(
                appBundlePath: bundlePath,
                identityHash: identityHash,
                keychainPath: keychainPath
            )
            let macOSDir = (bundlePath as NSString).appendingPathComponent("Contents/MacOS")
            let isWritable = fm.isWritableFile(atPath: bundlePath) && fm.isWritableFile(atPath: macOSDir)

            let ok: Bool
            if isWritable {
                let signRes = await Task.detached(priority: .userInitiated) {
                    Self.runProcess(executable: "/bin/bash", arguments: ["-c", signScript])
                }.value
                ok = (signRes.code == 0)
                if !ok {
                    let detail = signRes.output.trimmingCharacters(in: .whitespacesAndNewlines)
                    self.statusMessage = L10n.t(
                        "代码签名失败：\(detail.isEmpty ? "exit \(signRes.code)" : detail)",
                        "Code signing failed: \(detail.isEmpty ? "exit \(signRes.code)" : detail)",
                        language
                    )
                }
            } else {
                let adminRes = await Task.detached(priority: .userInitiated) {
                    Self.runAdminShellScript(signScript)
                }.value
                ok = (adminRes.code == 0)
                if !ok {
                    let detail = adminRes.output.trimmingCharacters(in: .whitespacesAndNewlines)
                    self.statusMessage = detail.isEmpty
                        ? L10n.t("未获取管理员授权或签名未完成。", "Administrator authorization cancelled or failed.", language)
                        : L10n.t("签名失败：\(detail)", "Signing failed: \(detail)", language)
                }
            }

            if ok {
                self.statusMessage = L10n.t(
                    "持久化代码签名已就绪 ✓（以后自动更新覆盖将保留所有系统权限，无需重新授权）",
                    "Persistent signature ready ✓ (Future updates keep Screen Recording & Accessibility permissions automatically)",
                    language
                )
                self.refreshSignatureStatus()
            }
            onFinished?(ok)
        }
    }

    // MARK: - Pure Testable Helpers

    public nonisolated static func parseCodesignAuthority(from output: String) -> AppSignatureStatus {
        let lines = output.components(separatedBy: .newlines)
        var authorities: [String] = []
        var isAdHoc = false

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.hasPrefix("Authority=") {
                let value = String(trimmed.dropFirst("Authority=".count))
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if !value.isEmpty {
                    authorities.append(value)
                }
            } else if trimmed.hasPrefix("Signature=") {
                let value = String(trimmed.dropFirst("Signature=".count))
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                    .lowercased()
                if value == "adhoc" || value == "ad-hoc" {
                    isAdHoc = true
                }
            }
        }

        if let local = authorities.first(where: { $0.contains(certificateCommonName) || $0.contains("LocalOCR") || $0.contains("Developer ID") }) {
            return .persistentLocal(identity: local)
        }
        if let firstAuthority = authorities.first {
            return .persistentLocal(identity: firstAuthority)
        }
        if isAdHoc {
            return .adHoc
        }
        return .unknown(output.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    public nonisolated static func classifySignatureStatus(
        authorityStatus: AppSignatureStatus,
        bundleCertSHA1: String?,
        localKeychainHashes: Set<String>
    ) -> AppSignatureStatus {
        guard case .persistentLocal(let identity) = authorityStatus,
              identity.contains(certificateCommonName) else {
            return authorityStatus
        }
        if let bundleCertSHA1 = bundleCertSHA1?.uppercased(), !bundleCertSHA1.isEmpty {
            let normalizedLocal = Set(localKeychainHashes.map { $0.uppercased() })
            if !normalizedLocal.contains(bundleCertSHA1) {
                return .persistentForeign(identity: identity)
            }
        }
        return authorityStatus
    }

    public nonisolated static func extractIdentityHash(from output: String) -> String? {
        for line in output.components(separatedBy: .newlines).reversed() {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.hasPrefix("IDENTITY_HASH=") {
                let candidate = String(trimmed.dropFirst("IDENTITY_HASH=".count))
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if candidate.count == 40, candidate.allSatisfy({ $0.isHexDigit }) {
                    return candidate.uppercased()
                }
            }
        }
        return nil
    }

    public nonisolated static func makeEnsureSigningIdentityScript(keychainPath: String) -> String {
        let escapedKeychain = keychainPath.replacingOccurrences(of: "'", with: "'\"'\"'")
        return """
        set -euo pipefail
        KEYCHAIN='\(escapedKeychain)'
        SIGN_CN="\(certificateCommonName)"
        OPENSSL_BIN="/usr/bin/openssl"
        if [ ! -x "$OPENSSL_BIN" ]; then
          OPENSSL_BIN="$(command -v openssl || true)"
        fi

        find_hash() {
          local h=""
          h="$(security find-identity -p codesigning "$KEYCHAIN" 2>/dev/null | awk -v cn="$SIGN_CN" '$0 ~ cn { print $2; exit }' || true)"
          if [ -z "$h" ]; then
            h="$(security find-identity -p codesigning 2>/dev/null | awk -v cn="$SIGN_CN" '$0 ~ cn { print $2; exit }' || true)"
          fi
          if [ -z "$h" ]; then
            h="$(security find-certificate -c "$SIGN_CN" -Z "$KEYCHAIN" 2>/dev/null | awk '/SHA-1 hash:/ { print $3; exit }' || true)"
          fi
          printf '%s' "$h"
        }

        HASH="$(find_hash)"
        if [ -z "$HASH" ]; then
          if [ -z "$OPENSSL_BIN" ] || [ ! -x "$OPENSSL_BIN" ]; then
            echo "OpenSSL not found (/usr/bin/openssl)" >&2
            exit 1
          fi
          TMP_D="$(mktemp -d)"
          trap 'rm -rf "$TMP_D"' EXIT
          cat > "$TMP_D/ext.cnf" <<'EOF'
        [ req ]
        default_bits = 2048
        distinguished_name = dn
        x509_extensions = codesign_ext
        prompt = no
        [ dn ]
        CN = \(certificateCommonName)
        O = HakuPlay
        [ codesign_ext ]
        keyUsage = digitalSignature
        extendedKeyUsage = codeSigning
        basicConstraints = CA:false
        subjectKeyIdentifier = hash
        EOF
          "$OPENSSL_BIN" req -x509 -newkey rsa:2048 -nodes \
            -keyout "$TMP_D/key.pem" -out "$TMP_D/cert.pem" \
            -days 3650 -config "$TMP_D/ext.cnf"
          if ! "$OPENSSL_BIN" pkcs12 -export \
            -out "$TMP_D/dev.p12" -inkey "$TMP_D/key.pem" \
            -in "$TMP_D/cert.pem" -passout pass:hakuplay 2>/dev/null; then
            "$OPENSSL_BIN" pkcs12 -export -legacy \
              -out "$TMP_D/dev.p12" -inkey "$TMP_D/key.pem" \
              -in "$TMP_D/cert.pem" -passout pass:hakuplay
          fi
          security import "$TMP_D/dev.p12" \
            -k "$KEYCHAIN" -P hakuplay -T /usr/bin/codesign -A
          security add-trusted-cert -d -r trustRoot -p codeSign \
            -k "$KEYCHAIN" "$TMP_D/cert.pem" >/dev/null 2>&1 || true
          HASH="$(find_hash)"
        fi

        if [ -z "$HASH" ]; then
          echo "Unable to locate usable \(certificateCommonName) certificate in keychain" >&2
          exit 1
        fi
        printf 'IDENTITY_HASH=%s\\n' "$HASH"
        """
    }

    public nonisolated static func makeSignAppBundleScript(
        appBundlePath: String,
        identityHash: String,
        keychainPath: String
    ) -> String {
        let escapedApp = appBundlePath.replacingOccurrences(of: "'", with: "'\"'\"'")
        let escapedHash = identityHash.replacingOccurrences(of: "'", with: "'\"'\"'")
        let escapedKeychain = keychainPath.replacingOccurrences(of: "'", with: "'\"'\"'")
        return """
        set -euo pipefail
        APP='\(escapedApp)'
        HASH='\(escapedHash)'
        KEYCHAIN='\(escapedKeychain)'
        xattr -cr "$APP" 2>/dev/null || true
        if [ -d "$APP/Contents/Frameworks" ]; then
          for lib in "$APP/Contents/Frameworks/"*.dylib; do
            [ -f "$lib" ] && codesign --force --sign "$HASH" --keychain "$KEYCHAIN" "$lib"
          done
        fi
        for bin in "$APP/Contents/MacOS/"*; do
          [ -f "$bin" ] && codesign --force --sign "$HASH" --keychain "$KEYCHAIN" "$bin"
        done
        codesign --force --sign "$HASH" --keychain "$KEYCHAIN" "$APP"
        codesign --verify --deep --strict "$APP"
        """
    }

    private nonisolated static func extractBundleLeafCertSHA1(appBundlePath: String) -> String? {
        let fm = FileManager.default
        let tmpDir = fm.temporaryDirectory.appendingPathComponent("playfolio_cert_\(UUID().uuidString)", isDirectory: true)
        try? fm.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tmpDir) }
        let prefix = tmpDir.appendingPathComponent("cert").path
        let extract = runProcess(
            executable: "/usr/bin/codesign",
            arguments: ["-d", "--extract-certificates=\(prefix)", appBundlePath]
        )
        guard extract.code == 0 else { return nil }
        let leafPath = prefix + "0"
        guard fm.fileExists(atPath: leafPath) else { return nil }
        let fp = runProcess(
            executable: "/usr/bin/openssl",
            arguments: ["x509", "-inform", "DER", "-in", leafPath, "-noout", "-fingerprint", "-sha1"]
        )
        guard fp.code == 0 else { return nil }
        let raw = fp.output.components(separatedBy: "=").last ?? ""
        let hex = raw.replacingOccurrences(of: ":", with: "").trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return hex.count == 40 ? hex : nil
    }

    private nonisolated static func findLocalKeychainCertSHA1Hashes() -> Set<String> {
        let keychainPath = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Keychains/login.keychain-db")
            .path
        let res = runProcess(
            executable: "/usr/bin/security",
            arguments: ["find-identity", "-p", "codesigning", keychainPath]
        )
        var hashes: Set<String> = []
        for line in res.output.components(separatedBy: .newlines) where line.contains(certificateCommonName) {
            let parts = line.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: " ")
            if parts.count >= 2 {
                let candidate = String(parts[1]).uppercased()
                if candidate.count == 40, candidate.allSatisfy({ $0.isHexDigit }) {
                    hashes.insert(candidate)
                }
            }
        }
        return hashes
    }

    // MARK: - Subprocess Helpers

    private nonisolated static func runProcess(
        executable: String,
        arguments: [String]
    ) -> (code: Int32, output: String) {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: executable)
        proc.arguments = arguments
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = pipe
        do {
            try proc.run()
            proc.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            let out = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return (proc.terminationStatus, out)
        } catch {
            return (-1, error.localizedDescription)
        }
    }

    private nonisolated static func runAdminShellScript(_ script: String) -> (code: Int32, output: String) {
        let escaped = script
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\n", with: "\\n")
        let appleScript = "do shell script \"\(escaped)\" with administrator privileges"
        return runProcess(executable: "/usr/bin/osascript", arguments: ["-e", appleScript])
    }
}
