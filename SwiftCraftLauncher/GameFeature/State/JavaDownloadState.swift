//
//  JavaDownloadState.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// An observable state object that tracks the progress of a Java runtime download.
@Observable
class JavaDownloadState {
    /// Indicates whether a download is currently in progress.
    var isDownloading = false

    /// The download progress as a value between 0 and 1.
    var progress: Double = 0

    /// Indicates whether the download has been cancelled.
    var isCancelled = false

    /// The Java version being downloaded.
    var version: String = ""

    /// Indicates whether an error has occurred during the download.
    var hasError = false

    /// Resets all properties to their initial values.
    func reset() {
        isDownloading = false
        progress = 0
        isCancelled = false
        version = ""
        hasError = false
    }

    /// Begins tracking a new download for the specified version.
    /// - Parameter version: The Java version to download.
    func startDownload(version: String) {
        self.version = version
        isDownloading = true
        progress = 0
        isCancelled = false
        hasError = false
    }

    /// Cancels the current download.
    func cancel() {
        isCancelled = true
    }

    /// Updates the current download progress.
    /// - Parameter progress: The current progress as a value between 0 and 1.
    func updateProgress(progress: Double) {
        self.progress = progress
    }

    /// Records an error and stops the download.
    func setError() {
        hasError = true
        isDownloading = false
    }
}
