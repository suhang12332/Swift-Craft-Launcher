//
//  ModPackDependencyInstaller+Files.swift
//  ModPackFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

extension ModPackDependencyInstaller {
    /// Downloads and installs all modpack files that are not excluded by environment constraints.
    /// - Returns: The files that failed to download (empty when all succeeded).
    static func installModPackFiles(
        files: [ModrinthIndexFile],
        resourceDir: URL,
        gameInfo _: GameVersionInfo,
        onProgressUpdate: (@Sendable (String, Int, Int, DownloadType) -> Void)?,
    ) async -> [ModrinthIndexFile] {
        let filesToDownload = files

        onProgressUpdate?("modpack.progress.files_download_started".localized(), 0, filesToDownload.count, .files)

        let semaphore = AsyncSemaphore(value: downloadSemaphoreValue)
        let completedCount = AtomicCounter()

        let results = await withTaskGroup(of: (Int, ModrinthIndexFile?).self) { group in
            for (index, file) in filesToDownload.enumerated() {
                group.addTask {
                    await semaphore.wait()
                    defer { Task { await semaphore.signal() } }

                    let success = await downloadSingleFile(file: file, resourceDir: resourceDir)

                    if success {
                        let currentCount = await completedCount.increment()
                        onProgressUpdate?(file.path, currentCount, filesToDownload.count, .files)
                        return (index, nil)
                    }

                    return (index, file)
                }
            }

            var results: [(Int, ModrinthIndexFile?)] = []
            for await result in group {
                results.append(result)
            }
            return results.sorted { $0.0 < $1.0 }
        }

        let failedFiles = results.compactMap(\.1)

        if !failedFiles.isEmpty {
            AppLog.modPack.error("\(failedFiles.count) files failed to download")
            return failedFiles
        }

        onProgressUpdate?("modpack.progress.files_download_completed".localized(), filesToDownload.count, filesToDownload.count, .files)

        return []
    }

    private static func downloadSingleFile(
        file: ModrinthIndexFile,
        resourceDir: URL,
    ) async -> Bool {
        if file.source == .curseforge,
           let projectId = file.curseForgeProjectId,
           let fileId = file.curseForgeFileId {
            return await downloadCurseForgeFile(
                projectId: projectId,
                fileId: fileId,
                resourceDir: resourceDir,
            )
        }
        return await downloadModrinthFile(file: file, resourceDir: resourceDir)
    }

    private static func downloadCurseForgeFile(
        projectId: Int,
        fileId: Int,
        resourceDir: URL,
    ) async -> Bool {
        guard let fileDetail = try? await CurseForgeService.fetchFileDetailThrowing(projectId: projectId, fileId: fileId) else {
            AppLog.modPack.error("Failed to fetch CurseForge file detail for project \(projectId), file \(fileId)")
            return false
        }

        return await downloadCurseForgeFileWithDetail(
            fileDetail: fileDetail,
            projectId: projectId,
            resourceDir: resourceDir,
        )
    }

    private static func downloadCurseForgeFileWithDetail(
        fileDetail: CurseForgeModFileDetail,
        projectId: Int,
        resourceDir: URL,
    ) async -> Bool {
        do {
            let downloadUrl: String
            if let directUrl = fileDetail.downloadUrl, !directUrl.isEmpty {
                downloadUrl = directUrl
            } else {
                downloadUrl = URLConfig.API.CurseForge.fallbackDownloadUrl(
                    fileId: fileDetail.id,
                    fileName: fileDetail.fileName,
                ).absoluteString
            }

            let effectiveModDetail = try await CurseForgeService.fetchModDetailThrowing(modId: projectId)
            let subDirectory = effectiveModDetail.directoryName
            let convertedDetail = CFToModrinthAdapter.convertProjectDetail(effectiveModDetail)

            let destinationPath = resourceDir
                .appendingPathComponent(subDirectory)
                .appendingPathComponent(fileDetail.fileName)

            try FileManager.default.createDirectory(
                at: destinationPath.deletingLastPathComponent(),
                withIntermediateDirectories: true,
            )

            let downloadedFile = try await DownloadManager.downloadFile(
                urlString: downloadUrl,
                destinationURL: destinationPath,
                expectedSha1: fileDetail.hash?.value,
                headers: CurseForgeService.getHeaders(),
            )

            // CurseForge hash algo 1 is SHA-1, which the download already verified.
            let hash: String? = if let fileHash = fileDetail.hash, fileHash.algo == 1, !fileHash.value.isEmpty {
                fileHash.value
            } else {
                await DIContainer.shared.core.modScanner.sha1Hash(of: downloadedFile)
            }

            if let hash, let convertedDetail {
                var detailWithFile = convertedDetail
                detailWithFile.fileName = fileDetail.fileName
                detailWithFile.type = detailWithFile.projectType
                DIContainer.shared.core.modScanner.saveToCache(hash: hash, detail: detailWithFile)
            }

            if let hash {
                await DIContainer.shared.core.modScanner.addResourceHash(
                    hash,
                    in: downloadedFile.deletingLastPathComponent(),
                )
            }

            return true
        } catch {
            AppLog.modPack.error("Failed to download CurseForge file: \(fileDetail.fileName)")
            return false
        }
    }

    private static func downloadModrinthFile(file: ModrinthIndexFile, resourceDir: URL) async -> Bool {
        guard let urlString = file.downloads.first, !urlString.isEmpty else {
            AppLog.modPack.error("File has no available download URL: \(file.path)")
            return false
        }

        let destinationPath = resourceDir.appendingPathComponent(file.path)

        let downloadedFile: URL
        do {
            downloadedFile = try await DownloadManager.downloadFile(
                urlString: urlString,
                destinationURL: destinationPath,
                expectedSha1: file.hashes["sha1"],
            )
        } catch {
            AppLog.modPack.error("Failed to download file: \(file.path)")
            return false
        }

        let hash: String? = if let expectedSha1 = file.hashes["sha1"], !expectedSha1.isEmpty {
            expectedSha1
        } else {
            await DIContainer.shared.core.modScanner.sha1Hash(of: downloadedFile)
        }

        if let hash,
           var detailWithFile = try? await ModrinthService.fetchModrinthDetailThrowing(by: hash) {
            let fileUrl = URL(fileURLWithPath: file.path)
            detailWithFile.fileName = fileUrl.lastPathComponent
            detailWithFile.type = AppPaths.resourceType(for: fileUrl)
            DIContainer.shared.core.modScanner.saveToCache(hash: hash, detail: detailWithFile)
        }

        if let hash {
            await DIContainer.shared.core.modScanner.addResourceHash(
                hash,
                in: downloadedFile.deletingLastPathComponent(),
            )
        }
        return true
    }
}
