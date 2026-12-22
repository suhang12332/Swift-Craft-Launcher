//
//  AppPaths.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Provides file system paths used throughout the application.
enum AppPaths {
    static var launcherSupportDirectory: URL {
        .applicationSupportDirectory.appendingPathComponent(Bundle.main.appName)
    }

    /// The root directory for authentication-related files.
    static var authDirectory: URL {
        launcherSupportDirectory.appendingPathComponent(AppConstants.DirectoryNames.auth, isDirectory: true)
    }

    static var runtimeDirectory: URL {
        launcherSupportDirectory.appendingPathComponent(AppConstants.DirectoryNames.runtime)
    }

    /// Returns the path to the Java executable for a given runtime version.
    static func javaExecutablePath(version: String) -> String {
        runtimeDirectory.appendingPathComponent(version).appendingPathComponent(AppConstants.JavaPath.jreBundle).path
    }

    static func javaExecutablePath(url: URL) -> String {
        url.appendingPathComponent(AppConstants.JavaPath.relative).path
    }

    static var metaDirectory: URL {
        launcherSupportDirectory.appendingPathComponent(AppConstants.DirectoryNames.meta)
    }

    static var librariesDirectory: URL {
        metaDirectory.appendingPathComponent(AppConstants.DirectoryNames.libraries)
    }

    static var nativesDirectory: URL {
        metaDirectory.appendingPathComponent(AppConstants.DirectoryNames.natives)
    }

    static var assetsDirectory: URL {
        metaDirectory.appendingPathComponent(AppConstants.DirectoryNames.assets)
    }

    static var versionsDirectory: URL {
        metaDirectory.appendingPathComponent(AppConstants.DirectoryNames.versions)
    }

    static var indexesDirectory: URL {
        assetsDirectory.appendingPathComponent(AppConstants.DirectoryNames.indexes)
    }

    static var objectsDirectory: URL {
        assetsDirectory.appendingPathComponent(AppConstants.DirectoryNames.objects)
    }

    static var profileRootDirectory: URL {
        profileRootDirectory(for: DIContainer.shared.ui.generalSettingsManager.currentWorkingPath)
    }

    static func profileRootDirectory(for workingPath: String) -> URL {
        URL(fileURLWithPath: workingPath, isDirectory: true)
            .appendingPathComponent(AppConstants.DirectoryNames.profiles, isDirectory: true)
    }

    static func profileDirectory(gameName: String) -> URL {
        profileRootDirectory.appendingPathComponent(gameName)
    }

    /// Returns the path to a game instance's `options.txt` file.
    static func optionsFile(gameName: String) -> URL {
        profileDirectory(gameName: gameName).appendingPathComponent(AppConstants.FileNames.option)
    }

    static func modsDirectory(gameName: String) -> URL {
        profileDirectory(gameName: gameName).appendingPathComponent(AppConstants.DirectoryNames.mods)
    }

    static func datapacksDirectory(gameName: String) -> URL {
        profileDirectory(gameName: gameName).appendingPathComponent(AppConstants.DirectoryNames.datapacks)
    }

    static func shaderpacksDirectory(gameName: String) -> URL {
        profileDirectory(gameName: gameName).appendingPathComponent(AppConstants.DirectoryNames.shaderpacks)
    }

    static func resourcepacksDirectory(gameName: String) -> URL {
        profileDirectory(gameName: gameName).appendingPathComponent(AppConstants.DirectoryNames.resourcepacks)
    }

    static func schematicsDirectory(gameName: String) -> URL {
        profileDirectory(gameName: gameName).appendingPathComponent(AppConstants.DirectoryNames.schematics, isDirectory: true)
    }

    static let profileSubdirectories = [
        AppConstants.DirectoryNames.shaderpacks,
        AppConstants.DirectoryNames.resourcepacks,
        AppConstants.DirectoryNames.mods,
        AppConstants.DirectoryNames.datapacks,
        AppConstants.DirectoryNames.crashReports,
    ]

    /// The system Appearance settings extension bundle that provides the theme thumbnails.
    static let appearanceBundle = Bundle(
        path: "/System/Library/ExtensionKit/Extensions/Appearance.appex",
    )
}

extension AppPaths {
    static func resourceDirectory(for type: String, gameName: String) -> URL? {
        switch type.lowercased() {
        case ResourceType.mod.rawValue: return modsDirectory(gameName: gameName)
        case ResourceType.datapack.rawValue: return datapacksDirectory(gameName: gameName)
        case ResourceType.shader.rawValue: return shaderpacksDirectory(gameName: gameName)
        case ResourceType.resourcepack.rawValue: return resourcepacksDirectory(gameName: gameName)
        default: return nil
        }
    }

    /// Infers the resource type from the file's parent directory name.
    /// - Parameter fileURL: The URL of the local resource file.
    /// - Returns: A resource type string, or `nil` if the type cannot be determined.
    static func resourceType(for fileURL: URL) -> String? {
        let parentDirName = fileURL.deletingLastPathComponent().lastPathComponent.lowercased()

        switch parentDirName {
        case AppConstants.DirectoryNames.mods.lowercased():
            return ResourceType.mod.rawValue
        case AppConstants.DirectoryNames.shaderpacks.lowercased():
            return ResourceType.shader.rawValue
        case AppConstants.DirectoryNames.resourcepacks.lowercased():
            return ResourceType.resourcepack.rawValue
        case AppConstants.DirectoryNames.datapacks.lowercased():
            return ResourceType.datapack.rawValue
        default:
            return nil
        }
    }

    /// The application cache directory, preferring the system standard location.
    static var appCache: URL {
        if let cachesDirectory = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first {
            return cachesDirectory.appendingPathComponent(Bundle.main.identifier)
        }
        AppLog.common.error("Unable to get system cache directory, using Cache under Application Support")
        return launcherSupportDirectory.appendingPathComponent("Cache", isDirectory: true)
    }

    /// The cache directory for Minecraft version manifests.
    static var versionCache: URL {
        appCache.appendingPathComponent(AppConstants.DirectoryNames.versions, isDirectory: true)
    }

    /// The cache directory for loader profiles.
    static var loaderCache: URL {
        appCache.appendingPathComponent(AppConstants.DirectoryNames.loaders, isDirectory: true)
    }

    /// The data directory for application-specific storage.
    static var dataDirectory: URL {
        launcherSupportDirectory.appendingPathComponent(AppConstants.DirectoryNames.data, isDirectory: true)
    }

    /// The directory for storing local skin library files.
    static var skinsDirectory: URL {
        dataDirectory.appendingPathComponent(AppConstants.DirectoryNames.skins, isDirectory: true)
    }

    /// The path to the game version database file.
    static var gameVersionDatabase: URL {
        dataDirectory.appendingPathComponent(AppConstants.FileNames.gameVersionDatabase)
    }
}

extension AppPaths {
    /// The standard `overrides` directory inside an extracted modpack archive.
    static func overridesDirectory(in extractedRoot: URL) -> URL {
        extractedRoot.appendingPathComponent(AppConstants.OverrideDirectoryNames.overrides, isDirectory: true)
    }

    /// The `client-overrides` directory inside an extracted modpack archive.
    static func clientOverridesDirectory(in extractedRoot: URL) -> URL {
        extractedRoot.appendingPathComponent(AppConstants.OverrideDirectoryNames.clientOverrides, isDirectory: true)
    }
}

extension URL {
    var javaPath: String {
        pathExtension == "bundle" ? AppPaths.javaExecutablePath(url: self) : path
    }
}
