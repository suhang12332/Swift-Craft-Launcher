//
//  DependencyResolver.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Unified dependency resolution for both Modrinth and CurseForge projects.
///
/// The core algorithm (fetch first version → resolve required deps in batches →
/// filter already-installed) is shared. Provider-specific fetching is injected
/// via closures so the resolver stays decoupled from either API.
enum DependencyResolver {
    /// Bundles the parameters shared across the resolution pipeline.
    struct Context {
        let type: String
        let cachePath: URL
        let id: String
        let selectedVersions: [String]
        let selectedLoaders: [String]
        let fetchVersions: @Sendable (String) async throws -> [ModrinthProjectDetailVersion]
        /// Fetches an exact version by ID. Providers without version-level lookup
        /// (e.g. CurseForge) leave this nil and fall back to the first compatible version.
        let fetchVersionById: (@Sendable (String) async throws -> ModrinthProjectDetailVersion)?
    }

    /// A resolved dependency plus the candidate versions fetched for it, so the
    /// installed check does not need to request the same version list again.
    private struct ResolvedDependency {
        let version: ModrinthProjectDetailVersion
        let candidateVersions: [ModrinthProjectDetailVersion]
    }

    /// Resolves missing dependencies for a project.
    static func resolveThrowing(_ context: Context) async throws -> ModrinthProjectDependency {
        let versions = try await context.fetchVersions(context.id)
        guard let firstVersion = versions.first else {
            return ModrinthProjectDependency(projects: [])
        }

        let requiredDeps = firstVersion.dependencies.filter {
            $0.dependencyType == "required" && $0.projectId != nil
        }

        let allDependencyVersions = try await resolveDependencyVersions(
            requiredDeps: requiredDeps,
            context: context,
        )

        let missingVersions = try await filterInstalled(
            dependencies: allDependencyVersions,
            context: context,
        )

        return ModrinthProjectDependency(projects: missingVersions)
    }

    /// Resolves dependency versions in batches with bounded concurrency.
    private static func resolveDependencyVersions(
        requiredDeps: [ModrinthVersionDependency],
        context: Context,
    ) async throws -> [ResolvedDependency] {
        let maxConcurrentTasks = 10
        var allVersions: [ResolvedDependency] = []
        var currentIndex = 0

        while currentIndex < requiredDeps.count {
            let endIndex = min(currentIndex + maxConcurrentTasks, requiredDeps.count)
            let batch = Array(requiredDeps[currentIndex ..< endIndex])
            currentIndex = endIndex

            let batchResults: [ResolvedDependency] = await withTaskGroup(
                of: ResolvedDependency?.self,
            ) { group in
                for dep in batch {
                    guard let projectId = dep.projectId else { continue }
                    group.addTask {
                        do {
                            if let versionId = dep.versionId, let fetchVersionById = context.fetchVersionById {
                                let version = try await fetchVersionById(versionId)
                                return ResolvedDependency(
                                    version: version,
                                    candidateVersions: [version],
                                )
                            } else {
                                let depVersions = try await context.fetchVersions(projectId)
                                guard let first = depVersions.first else {
                                    AppLog.common.error("No compatible dependency version found (ID: \(projectId))")
                                    return nil
                                }
                                return ResolvedDependency(
                                    version: first,
                                    candidateVersions: depVersions,
                                )
                            }
                        } catch {
                            let globalError = GlobalError.from(error)
                            AppLog.common.error(
                                "Failed to fetch dependency version (ID: \(projectId)): \(globalError.localizedDescription)",
                            )
                            return nil
                        }
                    }
                }

                var results: [ResolvedDependency] = []
                for await result in group {
                    if let dependency = result {
                        results.append(dependency)
                    }
                }
                return results
            }

            allVersions.append(contentsOf: batchResults)
        }

        return allVersions
    }

    /// Filters out dependency versions that are already installed.
    ///
    /// Uses the candidate versions already fetched during resolution instead of
    /// requesting each dependency's version list a second time.
    private static func filterInstalled(
        dependencies: [ResolvedDependency],
        context: Context,
    ) async throws -> [ModrinthProjectDetailVersion] {
        var missing: [ModrinthProjectDetailVersion] = []

        for dependency in dependencies {
            let isInstalled = await ModrinthService.isAnyVersionInstalled(
                versions: dependency.candidateVersions,
                type: context.type,
                modsDir: context.cachePath,
            )
            if !isInstalled {
                missing.append(dependency.version)
            }
        }

        return missing
    }
}
