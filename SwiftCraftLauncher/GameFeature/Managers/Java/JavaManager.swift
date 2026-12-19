//
//  JavaManager.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Manages local Java runtime installation, validation, and discovery.
class JavaManager {
    private let fileManager = FileManager.default

    init() { }

    func getJavaExecutablePath(version: String) -> String {
        AppPaths.javaExecutablePath(version: version)
    }

    func findJavaExecutable(version: String) async -> String {
        let javaPath = getJavaExecutablePath(version: version)

        guard fileManager.fileExists(atPath: javaPath) else {
            return ""
        }

        guard await canJavaRun(at: javaPath) else {
            return ""
        }

        return javaPath
    }

    /// Lists installed runtime component names in the runtime directory, excluding legacy and pre-release versions.
    func listInstalledRuntimeComponents() -> [String] {
        let base = AppPaths.runtimeDirectory
        guard let names = try? fileManager.contentsOfDirectory(atPath: base.path) else {
            return []
        }
        return names.filter { name in
            guard !AppConstants.gameSettingsRuntimeExcludedComponents.contains(name) else { return false }
            var isDir: ObjCBool = false
            let path = base.appendingPathComponent(name).path
            guard fileManager.fileExists(atPath: path, isDirectory: &isDir), isDir.boolValue else {
                return false
            }
            let javaPath = getJavaExecutablePath(version: name)
            return fileManager.isExecutableFile(atPath: javaPath)
        }
    }

    func canJavaRun(at javaPath: String) async -> Bool {
        guard let exitCode = await runJavaCommand(at: javaPath)?.exitCode else {
            return false
        }

        guard exitCode == 0 else {
            AppLog.game.error("Java launch verification failed, exit code: \(exitCode)")
            return false
        }

        AppLog.game.debug("Java launch verification succeeded: \(javaPath)")
        return true
    }

    /// Returns the Java major version reported by `java -version`, or nil when the runtime can't run.
    func javaMajorVersion(at javaPath: String) async -> Int? {
        guard let result = await runJavaCommand(at: javaPath, captureOutput: true),
              result.exitCode == 0 else {
            return nil
        }
        return Self.parseMajorVersion(fromVersionOutput: result.output)
    }

    /// Parses the major version from `java -version` output such as `openjdk version "21.0.2"` or `java version "1.8.0_392"`.
    static func parseMajorVersion(fromVersionOutput output: String) -> Int? {
        guard let marker = output.range(of: "version \""),
              let end = output[marker.upperBound...].firstIndex(of: "\"") else {
            return nil
        }
        let parts = output[marker.upperBound..<end].split { !$0.isNumber }.compactMap { Int($0) }
        guard let first = parts.first else { return nil }
        if first == 1, parts.count > 1 {
            return parts[1]
        }
        return first
    }

    private func runJavaCommand(at javaPath: String, captureOutput: Bool = false) async -> (exitCode: Int32, output: String)? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: javaPath)
        process.arguments = ["-version"]
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        let outputPipe = captureOutput ? Pipe() : nil
        process.standardError = outputPipe ?? FileHandle.nullDevice

        do {
            try process.run()
        } catch {
            AppLog.game.error("Failed to run Java command at \(javaPath): \(error.localizedDescription)")
            return nil
        }

        let deadline = Date().addingTimeInterval(5)
        while process.isRunning, Date() < deadline {
            try? await Task.sleep(for: .milliseconds(100))
        }

        guard !process.isRunning else {
            AppLog.game.error("Java launch verification timed out: \(javaPath)")
            process.terminate()
            return nil
        }

        let output = outputPipe.flatMap { String(bytes: $0.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) } ?? ""
        return (process.terminationStatus, output)
    }

    /// Ensures a Java runtime exists for the specified version, downloading if necessary.
    /// - Parameter version: The Java version component name.
    /// - Returns: The path to the Java executable, or an empty string if unavailable.
    func ensureJavaExists(version: String) async -> String {
        let existingPath = await findJavaExecutable(version: version)
        if !existingPath.isEmpty {
            AppLog.game.info("Java version \(version) already exists")
            return existingPath
        }

        AppLog.game.info("Java version \(version) not found, starting download...")
        await DIContainer.shared.system.javaDownloadManager.downloadJavaRuntime(version: version)
        AppLog.game.info("Java version \(version) download completed")

        let newPath = await findJavaExecutable(version: version)
        if newPath.isEmpty {
            AppLog.game.error("Java version \(version) download completed but still unable to find usable Java executable")
        }
        return newPath
    }

    func findDefaultJavaPath(for gameVersion: String) async -> String {
        do {
            let manifest = try await ModrinthService.fetchVersionInfo(from: gameVersion)
            let component = manifest.javaVersion.component

            return getJavaExecutablePath(version: component)
        } catch {
            AppLog.game.error("Failed to get game version info: \(error.localizedDescription)")
            return ""
        }
    }
}
