import Foundation

/// Protocol for containers that can be used directly as the root of a KeyPath
/// (e.g. `@Autowired(\HomeDI.statusUseCase)` without `extension DIContainer`).
public protocol DIKeyPathContainer {
    init()
}

/// Root container for KeyPath-based dependency resolution.
///
/// Extend `DIContainer` to expose feature-specific containers:
/// ```swift
/// extension DIContainer {
///     var home: HomeDI { HomeDI.container }
/// }
/// ```
public final class DIContainer {
    public static let shared = DIContainer()
    public init() {}

    /// Register or override a dependency on its bound resolver via KeyPath.
    public func register<Service>(
        _ keyPath: KeyPath<DIContainer, DIFactory<Service>>,
        scope: ScopeType? = nil,
        factory: @escaping (DependencyResolver) -> Service
    ) {
        let entry = self[keyPath: keyPath]
        entry.resolver.register(Service.self, scope: scope ?? entry.scope, factory: factory)
    }

    /// Register or override a dependency on its bound resolver via KeyPath.
    public func register<Service>(
        _ keyPath: KeyPath<DIContainer, DIFactory<Service>>,
        scope: ScopeType? = nil,
        factory: @escaping () -> Service
    ) {
        register(keyPath, scope: scope) { _ in factory() }
    }
}

extension DependencyResolver {
    /// Register or override a dependency on this resolver using a `DIContainer` KeyPath.
    public func register<Service>(
        _ keyPath: KeyPath<DIContainer, DIFactory<Service>>,
        scope: ScopeType? = nil,
        factory: @escaping (DependencyResolver) -> Service
    ) {
        let entry = DIContainer.shared[keyPath: keyPath]
        register(Service.self, scope: scope ?? entry.scope, factory: factory)
    }

    /// Register or override a dependency on this resolver using a `DIContainer` KeyPath.
    public func register<Service>(
        _ keyPath: KeyPath<DIContainer, DIFactory<Service>>,
        scope: ScopeType? = nil,
        factory: @escaping () -> Service
    ) {
        register(keyPath, scope: scope) { _ in factory() }
    }
}

/// A typed dependency entry bound to a `DependencyResolver` (such as a `DIScope`).
public struct DIFactory<Service> {
    public let resolver: DependencyResolver
    public let scope: ScopeType
    private let factory: (DependencyResolver) -> Service

    public init(
        resolver: DependencyResolver = .shared,
        scope: ScopeType = .weak,
        factory: @escaping (DependencyResolver) -> Service
    ) {
        self.resolver = resolver
        self.scope = scope
        self.factory = factory
    }

    public init(
        resolver: DependencyResolver = .shared,
        scope: ScopeType = .weak,
        factory: @escaping () -> Service
    ) {
        self.init(resolver: resolver, scope: scope) { _ in factory() }
    }

    public init<Scope: DIScope>(
        _: Scope.Type,
        scope: ScopeType = .weak,
        factory: @escaping (DependencyResolver) -> Service
    ) {
        self.init(resolver: Scope.shared, scope: scope, factory: factory)
    }

    public init<Scope: DIScope>(
        _: Scope.Type,
        scope: ScopeType = .weak,
        factory: @escaping () -> Service
    ) {
        self.init(resolver: Scope.shared, scope: scope) { _ in factory() }
    }

    /// Override registration for tests or previews.
    public func register(_ override: @escaping (DependencyResolver) -> Service) {
        resolver.register(Service.self, scope: scope, factory: override)
    }

    /// Override registration for tests or previews.
    public func register(_ override: @escaping () -> Service) {
        resolver.register(Service.self, scope: scope) { _ in override() }
    }

    internal func ensureRegistered() {
        resolver.registerIfAbsent(Service.self, scope: scope, factory: factory)
    }

    /// Ensure the default factory is registered (if absent) and resolve an instance.
    public func resolve() -> Service {
        ensureRegistered()
        return resolver.resolve(Service.self)
    }
}
