//
//  ModScanner+ResourceScan.swift
//  GameFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Resource directory scanning with support for paginated and concurrent detail resolution.
extension ModScanner {
    /// Enumerates the directory directly. A missing directory is distinct from an empty one for the watcher.
    nonisolated static func archiveFiles(in directory: URL) async throws -> [URL]? {
        do {
            let contents = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            return contents.filter { archiveExtensions.contains($0.pathExtension.lowercased()) }
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
            return nil
        } catch {
            throw GlobalError.fileSystem(
                i18nKey: "error.filesystem.directory_read_failed",
                level: .silent,
                message: "failed to read directory: \(directory.path), error: \(error.localizedDescription)",
            )
        }
    }

    /// Calculates the start index, end index, and whether more pages remain for the given pagination parameters.
    func calculatePageRange(
        totalCount: Int,
        page: Int,
        pageSize: Int,
    ) -> (startIndex: Int, endIndex: Int, hasMore: Bool)? {
        guard totalCount > 0 else {
            return nil
        }

        let safePage = max(page, 1)
        let safePageSize = max(pageSize, 1)
        let startIndex = (safePage - 1) * safePageSize
        let endIndex = min(startIndex + safePageSize, totalCount)

        guard startIndex < totalCount else {
            return nil
        }

        return (startIndex, endIndex, endIndex < totalCount)
    }

    /// Concurrently scans a list of file URLs and returns their resolved details.
    func scanFilesConcurrently(
        fileURLs: [URL],
        semaphore: AsyncSemaphore,
    ) async -> [ModrinthProjectDetail] {
        await withTaskGroup(of: ModrinthProjectDetail?.self) { group in
            for fileURL in fileURLs {
                group.addTask {
                    await semaphore.wait()
                    let detail = Task.isCancelled ? nil : try? await self.getModrinthProjectDetail(for: fileURL)
                    await semaphore.signal()
                    return detail
                }
            }

            var results: [ModrinthProjectDetail] = []
            for await case let detail? in group {
                results.append(detail)
            }
            return results
        }
    }

    /// Scans a list of files by page, resolving details only for the requested page.
    func scanResourceFilesPage(
        fileURLs: [URL],
        page: Int,
        pageSize: Int,
    ) async -> ([ModrinthProjectDetail], Bool) {
        guard let pageRange = calculatePageRange(
            totalCount: fileURLs.count,
            page: page,
            pageSize: pageSize,
        ) else {
            return ([], false)
        }

        let pageFiles = Array(fileURLs[pageRange.startIndex ..< pageRange.endIndex])
        let concurrentCount = DIContainer.shared.ui.gameSettingsManager.concurrentDownloads
        let semaphore = AsyncSemaphore(value: concurrentCount)
        let results = await scanFilesConcurrently(fileURLs: pageFiles, semaphore: semaphore)

        return (results, pageRange.hasMore)
    }
}
