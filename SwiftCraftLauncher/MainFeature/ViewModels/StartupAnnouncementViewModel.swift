//
//  StartupAnnouncementViewModel.swift
//  MainFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation
import SwiftUI

/// Manages startup announcement display and acknowledgment state.
@MainActor
@Observable
final class StartupAnnouncementViewModel {
    var hasAnnouncement: Bool = false
    var announcementData: AnnouncementData?

    private var hasCheckedAnnouncement = false

    init() { }

    /// Checks for a new announcement if one hasn't been checked yet.
    func checkAnnouncementIfNeeded() async {
        guard !hasCheckedAnnouncement else { return }
        hasCheckedAnnouncement = true

        await checkAnnouncement()
    }

    private func checkAnnouncement() async {
        let container = DIContainer.shared
        let version = Bundle.main.appVersion
        let language = container.ui.languageManager.selectedLanguage

        let data = await Task.detached(priority: .utility) { () async -> AnnouncementData? in
            if container.ui.announcementStateManager.isAnnouncementAcknowledgedForCurrentVersion() {
                return nil
            }

            return try? await container.system.gitHubService.fetchAnnouncement(
                version: version,
                language: language,
            )
        }.value

        if let data {
            hasAnnouncement = true
            announcementData = data
        } else {
            hasAnnouncement = false
            announcementData = nil
        }
    }
}
