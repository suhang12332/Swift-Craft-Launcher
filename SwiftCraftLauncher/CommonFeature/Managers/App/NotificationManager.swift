//
//  NotificationManager.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation
import os
import UserNotifications

/// `@unchecked Sendable`: the class is stateless, so sharing one instance is safe.
final class NotificationCenterDelegate: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    /// `UNUserNotificationCenter.delegate` is a weak reference, so the delegate must be held strongly.
    static let shared = NotificationCenterDelegate()

    func userNotificationCenter(
        _: UNUserNotificationCenter,
        willPresent _: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void,
    ) {
        completionHandler([.banner, .list, .sound, .badge])
    }
}

enum NotificationManager {
    /// Sends a local notification with the specified title and body.
    /// - Parameters:
    ///   - title: The notification title.
    ///   - body: The notification body text.
    /// - Throws: A `GlobalError` when the notification fails to send.
    static func send(title: String, body: String) async throws {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            UNUserNotificationCenter.current().add(request) { error in
                if let error {
                    AppLog.common.error("Error adding notification request：\(error.localizedDescription)")
                    continuation.resume(
                        throwing: GlobalError.resource(
                            i18nKey: "error.resource.notification_send_failed",
                            level: .silent,
                            message: "Failed to add notification request '\(title)': \(error.localizedDescription)",
                        ),
                    )
                    return
                }
                continuation.resume(returning: ())
            }
        }
    }

    /// Requests authorization to display notifications.
    /// - Throws: A `GlobalError` when authorization is denied or fails.
    static func requestAuthorization() async throws {
        do {
            let granted = try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])

            if granted {
                AppLog.common.info("Notification permission granted")
            } else {
                throw GlobalError.configuration(
                    i18nKey: "error.configuration.notification_permission_denied",
                    level: .notification,
                    message: "User denied notification permission",
                )
            }
        } catch {
            if error is GlobalError {
                throw error
            } else {
                throw GlobalError.configuration(
                    i18nKey: "error.configuration.notification_permission_request_failed",
                    level: .notification,
                    message: "Notification permission request failed: \(error.localizedDescription)",
                )
            }
        }
    }

    /// Requests notification authorization silently, logging errors instead of throwing.
    static func requestAuthorizationIfNeeded() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        guard settings.authorizationStatus == .notDetermined else { return }

        do {
            try await requestAuthorization()
        } catch {
            let globalError = GlobalError.from(error)
            AppLog.common.error("Failed to request notification permission: \(globalError.localizedDescription)")
            DIContainer.shared.core.errorHandler.handle(globalError)
        }
    }
}
