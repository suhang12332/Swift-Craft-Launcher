//
//  LazyViewModel.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Creates a reference-type model the first time it is accessed.
///
/// SwiftUI evaluates a view's `@State` initial values every time the view is
/// initialized, even though it keeps only the first value. Constructing a view
/// model directly in a view's `init` therefore creates a throwaway model
/// (including its services and observation tasks) on every parent re-render.
/// Wrapping the construction in `LazyViewModel` keeps that cost to a closure
/// allocation.
@MainActor
final class LazyViewModel<Model: AnyObject> {
    private var storage: Model?
    private let make: @MainActor () -> Model

    init(make: @escaping @MainActor () -> Model) {
        self.make = make
    }

    var value: Model {
        if let storage {
            return storage
        }
        let model = make()
        storage = model
        return model
    }
}
