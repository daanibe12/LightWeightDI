# LightWeightDI

![macOS](https://img.shields.io/badge/macOS-13+-green)
![iOS](https://img.shields.io/badge/iOS-14+-red)
![tvOS](https://img.shields.io/badge/tvOS-16+-blue)
[![Swift Package Manager](https://img.shields.io/badge/Swift%20Package%20Manager-compatible-brightgreen.svg)](https://github.com/apple/swift-package-manager)

A small, self-contained dependency injection library for Swift on Apple platforms. No third-party runtime dependencies.

## Features

- **`DependencyResolver`** — register and resolve dependencies by type
- **`@Autowired`** — property-wrapper injection with lazy resolution on first access
- **`@AutowiredObject`** — SwiftUI injection for `ObservableObject` view models
- **Three scopes** — `.weak` (default), `.application`, and `.graph`
- **Nested resolution** — factories receive the resolver so dependencies chain through the same container
- **Thread-safe** — internal `NSRecursiveLock` around container state; graph sessions are passed down the call stack, so concurrent resolves never borrow each other's tree; **`initialize()` waits for in-flight `resolve` calls** before clearing (0.6.10+)
- **Graph scope** — deduplicates instances within one object tree (UseCase / Repository diamonds), isolated by owning root so navigation stacks do not collide
- **Business containers (0.6.8+)** — optional separate `DependencyResolver` tables via `DIScope` (formerly `DIResolverScope`) and `@Autowired(HomeDI.self)`
- **KeyPath containers (0.6.11+)** — `DIContainer` and `DIFactory` for KeyPath injection (`@Autowired(\.home.statusUseCase)`, `@AutowiredObject(\.home.viewModel)`) and KeyPath overrides (`register(\.greeting)`), fully compatible with existing `register(Type.self)` and `@Autowired`

## Releases

### 0.6.12

- **Docs:** Updated `LICENSE` copyright (`2024-2026 daisuke_ebina`) and bumped the SPM pin example to `0.6.12`

### 0.6.11

- **New:** `DIContainer` and `DIFactory` for KeyPath-based resolution across `DependencyResolver.shared` and feature containers (`DIScope` / custom `DependencyResolver` instances)
- **New:** `@Autowired(\.home.service)` and `@AutowiredObject(\.home.viewModel)` with automatic lazy `registerIfAbsent`
- **New:** `DependencyResolver.register(\.keyPath)` and `DIContainer.register(\.keyPath)` for overriding registrations via KeyPath
- **Renamed:** `DIResolverScope` → `DIScope` (`DIResolverScope` remains as a deprecated `typealias` for backward compatibility)
- **Unchanged:** all existing `register(Type.self)`, `@Autowired`, `@Autowired(Scope.self)`, `init(resolver:)`, and `@AutowiredObject` APIs. See [RELEASE_NOTES_0.6.11.md](RELEASE_NOTES_0.6.11.md).

### 0.6.10

- **Fix:** `DependencyResolver.initialize()` waits until in-flight `resolve` work finishes (`trackInflightResolve` + `waitUntilNoInflightResolves`) before clearing registrations and caches on that container
- **Release:** merges `feature/add_conduct_load` — pin **`from: "0.6.10"`** instead of the branch
- **Unchanged:** unqualified `@Autowired`, `DIResolverScope`, `init(resolver:)`, `@AutowiredObject`
- **Note:** parallel tests that all call `initialize()` on `DependencyResolver.shared` still need host-app discipline (`DependencyResolver()` / `DIResolverScope`, register once / no tearDown restore on `shared`, or non-parallel test classes). See [RELEASE_NOTES_0.6.10.md](RELEASE_NOTES_0.6.10.md).

### 0.6.9

- **Removed:** `DIRoots` and `@Autowired(\.app)` / KeyPath injection (use `@Autowired(HomeDI.self)` instead)
- **Unchanged:** unqualified `@Autowired`, `DIResolverScope`, `init(resolver:)`

### 0.6.8

- **Superseded by 0.6.9** for new integrations (included short-lived `DIRoots` API)
- **New:** `DIResolverScope`, scoped `@Autowired(Scope.self)`, `init(resolver:)`

### 0.6.8 (scoped injection summary)

- **Additive** — unqualified `@Autowired` still uses `DependencyResolver.shared`
- **`ScopeType` vs `DIResolverScope`:** lifetime vs which resolver table
- **`@AutowiredObject`:** still `DependencyResolver.shared` only

### 0.6.7

Ships all changes since the last tag **0.6.0** (there was no **0.6.5** release).

- **New:** `@AutowiredObject` — inject an `ObservableObject` view model into a SwiftUI `View`
- **Fix:** `.graph` is keyed by owner identity (`GraphKey`: type + tree ID), so separate screens / holders do not share UseCase or Repository while both stay alive (`NavigationStack`, and similar); diamonds inside one owner still deduplicate
- **Fix:** registrations and caches use `ObjectIdentifier(type)`, so two types with the same name in different modules no longer collide
- **Fix:** graph sessions are no longer held on the resolver as a shared stack; background resolves no longer join another screen's tree
- **Fix:** `endGraphSession()` with no matching `startGraphSession()` is ignored instead of trapping
- **Breaking:** CocoaPods removed — SPM only (pin **0.6.0** if you must stay on CocoaPods)

### 0.6.0

- Graph scope, `@Autowired`, and three-scope container API

## Requirements

| Platform | Version |
|----------|---------|
| iOS      | 14.0+   |
| macOS    | 13.0+   |
| tvOS     | 16.0+   |
| Swift    | 5.9+    |

## Installation

LightWeightDI is distributed through Swift Package Manager.

**Xcode:** File → Add Package Dependencies → enter the repository URL.

**Package.swift:**

```swift
dependencies: [
    .package(url: "https://github.com/daanibe12/LightWeightDI.git", from: "0.6.12")
],
targets: [
    .target(
        name: "YourApp",
        dependencies: ["LightWeightDI"]
    )
]
```

> **CocoaPods is not supported as of 0.6.7.** Use Swift Package Manager.

## Quick start

Register types at app launch (e.g. in `AppDelegate` or `@main` `App` initializer), then use `@Autowired` on each type.

```swift
import LightWeightDI

// 1. Register (Composition Root) — .graph for screen-scoped trees, .application for app singletons
DependencyResolver.shared.register(UserRepositoryProtocol.self, scope: .application) { _ in
    UserRepository()
}
DependencyResolver.shared.register(ProfileViewModel.self, scope: .graph) { _ in ProfileViewModel() }

// 2. Types — dependencies via @Autowired, not init parameters
final class ProfileViewModel: AnyObject {
    @Autowired var repository: UserRepositoryProtocol
}

final class ProfileViewController: AnyObject {
    @Autowired var viewModel: ProfileViewModel
}

// 3. Use — resolved on first property access
let viewController = ProfileViewController()
let vm = viewController.viewModel  // ProfileViewModel resolved here
let repo = vm.repository          // UserRepository resolved here
```

## Registration

Two `register` overloads are supported:

```swift
func register<Service>(
    _ type: Service.Type,
    scope: ScopeType = .weak,
    factory: @escaping () -> Service
)

func register<Service>(
    _ type: Service.Type,
    scope: ScopeType = .weak,
    factory: @escaping (DependencyResolver) -> Service
)
```

**Legacy style** (`() -> Service`):

```swift
DependencyResolver.shared.register(GreeterProtocol.self, scope: .application) {
    Greeter(name: "Hello")
}
```

**Nested resolve in factory** — pass the resolver parameter:

```swift
resolver.register(AuthService.self, scope: .application) { r in
    AuthService(client: r.resolve(NetworkClient.self))
}
```

`{ _ in Foo() }` works with both overloads; `{ Foo() }` uses the legacy `() -> Service` overload.

### Business containers (0.6.8+)

Use a **separate `DependencyResolver` per feature** when you want isolated registration tables. This is **`DIScope`** (formerly `DIResolverScope`), not `ScopeType`.

```swift
enum HomeDI: DIScope {
    static let shared = DependencyResolver()
}

func bootstrap() {
    DependencyResolver.shared.register(GlobalService.self, scope: .application) { _ in GlobalService() }
    HomeDI.shared.register(SomeUseCase.self, scope: .graph) { _ in DefaultSomeUseCase() }
}

final class FeatureViewModel {
    @Autowired var global: GlobalService
    @Autowired(HomeDI.self) var useCase: SomeUseCase
}
```

- **Unlabeled** `@Autowired` always uses `DependencyResolver.shared`.
- Register and inject on the **same** resolver for a given type.
- `.application` caches are **per resolver**; `initialize()` clears **one table at a time**.

### KeyPath containers (0.6.11+)

Use **`DIContainer`**, **`DIKeyPathContainer`**, and **`DIFactory`** when you want KeyPath-based resolution (`@Autowired(\.home.useCase)`, `@Autowired(\Home.useCase)`, `@AutowiredObject(\.home.viewModel)`) with compile-time safety and per-feature isolation.

#### Comparison: Merits of Each Style

| Style | Syntax | Key Merits | Best For |
|---|---|---|---|
| **Classic (`DependencyResolver.shared`)** | `@Autowired var repo: Repo` | Zero `DIFactory` boilerplate; shortest property declaration; works with `setUp()` | Small apps or existing codebases already using `setUp()` |
| **Individual Container (`DIScope`)** | `@Autowired(HomeDI.self) var repo: Repo` | Isolates `.application` / `.graph` / `initialize()` per feature or session; no `DIFactory` boilerplate; parallel-test friendly | Splitting legacy/large apps by feature or auth session without KeyPath setup |
| **Root Container (`DIContainer` + KeyPath)** | `@Autowired(\.home.useCase) var useCase: UseCase` | Compile-time missing-registration checks; zero `setUp()`; `\.` autocomplete discovers all features from one root; easy KeyPath test overrides | Teams wanting a single `Factory`-like entry point with full autocomplete |
| **Direct KeyPath (`DIKeyPathContainer`)** | `@Autowired(\Home.useCase) var useCase: UseCase` | All KeyPath benefits **without** `extension DIContainer`; works with `typealias` (e.g. `typealias Home = HomeDI`); self-contained per feature module | Modularized apps where each feature owns its container independently |

All four styles run on the same `DependencyResolver` engine and can be mixed in the same screen tree (sharing `.graph` / `.application` caches and `register` overrides on the same container).

#### Why use KeyPath containers? (Benefits & Use Cases)

- **Compile-time safety:** Missing or mistyped KeyPath definitions fail at compile time instead of crashing at runtime.
- **Zero `setUp()` boilerplate:** `DIFactory` registers itself lazily via `registerIfAbsent` on first access.
- **Feature & session isolation:** Split containers by feature (`HomeDI`, `LoginDI`) or auth lifecycle (`SessionDI` vs `AppDI`). Calling `SessionDI.shared.initialize()` on logout clears session-scoped `.application` caches without touching app-wide singletons.
- **Per-owner `.graph` isolation:** Even when multiple screens stay alive (`NavigationStack` / `UINavigationController`), `.graph` dependencies stay isolated per screen tree while deduplicating diamonds inside each screen.
- **Parallel test friendly:** Feature containers and standalone `DependencyResolver()` instances do not contend on `DependencyResolver.shared`.

#### Styles & Patterns

Choose the style that fits your codebase — all styles can be mixed freely:

```swift
// 1. Root DIContainer + KeyPath (short `\.home.xxx` syntax)
extension DIContainer {
    var apiClient: DIFactory<APIClientProtocol> {
        DIFactory(scope: .application) { APIClient() } // uses DependencyResolver.shared
    }

    var home: HomeDI { HomeDI() }
}

// 2. Feature container (DIScope + DIKeyPathContainer)
final class HomeDI: DIScope, DIKeyPathContainer {
    static let shared = DependencyResolver()

    var repository: DIFactory<HomeRepositoryProtocol> {
        DIFactory(Self.self, scope: .application) { HomeRepository() }
    }

    var useCase: DIFactory<HomeUseCaseProtocol> {
        DIFactory(Self.self, scope: .graph) { DefaultHomeUseCase() }
    }

    var viewModel: DIFactory<HomeViewModel> {
        DIFactory(Self.self, scope: .weak) { HomeViewModel() }
    }
}

// Optional typealias for direct KeyPath without `extension DIContainer`
typealias Home = HomeDI

// 3. Usage across UIKit, SwiftUI ObservableObject, and @Observable
final class HomeViewModel: ObservableObject {
    @Autowired(\.apiClient) var apiClient: APIClientProtocol      // shared via DIContainer
    @Autowired(\.home.useCase) var useCase: HomeUseCaseProtocol   // feature via DIContainer
    @Autowired(\Home.repository) var repo: HomeRepositoryProtocol // direct via DIKeyPathContainer + typealias
}

struct HomeView: View {
    @AutowiredObject(\.home.viewModel) var viewModel: HomeViewModel
    // or: @AutowiredObject(\Home.viewModel) var viewModel: HomeViewModel
    var body: some View { Text("Home") }
}

@Observable
final class ModernHomeViewModel {
    @ObservationIgnored @Autowired(\.home.useCase) var useCase: HomeUseCaseProtocol
}
```

#### Coexistence with existing `register(Type.self)`

KeyPath injection and classic type-based `register(Type.self)` / `@Autowired` share the **same underlying `DependencyResolver`** and **same `.graph` / `.application` caches** whenever they target the same container:

```swift
// Legacy registration on HomeDI.shared
HomeDI.shared.register(LegacyHelper.self, scope: .graph) { _ in LegacyHelper() }

final class HybridUseCase {
    @Autowired(\.home.repository) var repo: HomeRepositoryProtocol // KeyPath
    @Autowired(HomeDI.self) var helper: LegacyHelper             // Classic DIScope
}
```

You can adopt KeyPath containers incrementally without rewriting existing registrations.

#### Testing & SwiftUI Preview Patterns

- **Minimal setup:** Only override what the test needs; everything else auto-registers from `DIFactory`.
- **Reset one container at a time:** Call `HomeDI.shared.initialize()` instead of wiping `DependencyResolver.shared`.
- **Override via KeyPath:**
  ```swift
  HomeDI.shared.initialize()
  DIContainer.shared.home.useCase.register { MockHomeUseCase() }
  // or:
  DIContainer.shared.register(\.home.useCase) { MockHomeUseCase() }
  // or on a normal resolver:
  DependencyResolver.shared.register(\.apiClient) { MockAPIClient() }
  // classic type-based override also works for KeyPath @Autowired (and vice versa):
  DependencyResolver.shared.register(APIClientProtocol.self) { MockAPIClient() }
  ```
- **Override scope in tests:** `DIContainer.shared.register(\.home.useCase, scope: .application) { SpyUseCase() }` lets a test inspect the same spy instance across multiple owners.
- **Direct property assignment:** `viewModel.useCase = MockHomeUseCase()` overrides only that instance without touching the container.
- **SwiftUI Previews:**
  ```swift
  #Preview {
      let _ = DIContainer.shared.register(\.home.viewModel) { PreviewHomeViewModel() }
      HomeView()
  }
  ```

### When to use `(DependencyResolver) -> Service`

Use the resolver parameter when the factory calls `r.resolve`. A `() -> Service` factory cannot reach the **current** container without hard-coding `DependencyResolver.shared`, which breaks isolated test containers and graph-scope sharing on a non-`shared` resolver.

## Scopes

| Scope | Behavior | Typical use |
|-------|----------|-------------|
| **`.weak`** (default) | New instance on every `resolve` | ViewModels / presenters owned by a screen, transient helpers |
| **`.application`** | Single instance for the lifetime of the resolver (until `initialize()`) | App-wide singletons (API client, settings) |
| **`.graph`** | One instance per type **within one object tree** (session keyed by the owning instance); weakly reused on that same tree while references remain | UseCase / Repository shared inside one screen tree (diamond dependencies) |

### `.weak` (default)

```swift
resolver.register(TransientService.self) { _ in TransientService() }
// same as scope: .weak

let x = resolver.resolve(TransientService.self)
let y = resolver.resolve(TransientService.self)
// x !== y, factory runs every time
```

> **Naming note:** `.weak` here means *transient* (no instance cache in the container). It is not ARC `weak`. The container only stores the factory closure.

For nested `@Autowired` graphs and shared instances **inside one screen tree**, register with **`.graph`** explicitly.

### `.application`

```swift
resolver.register(Database.self, scope: .application) { _ in Database() }

let db1 = resolver.resolve(Database.self)
let db2 = resolver.resolve(Database.self)
// db1 === db2, factory runs once
```

### `.graph`

Graph scope deduplicates instances **inside one object tree**:

1. **During a single `resolve` / graph session** — nested `r.resolve` calls share via `activeGraphCache`.
2. **Across `@Autowired` on the same owner (and objects created in that tree)** — each class owner gets a graph identity; further resolves reuse that tree’s `weakGraphCache` while strong references remain.

Different owners (two screens, two holders) get **different** graph identities, so they do **not** share `.graph` instances even while both are alive — for example on a `NavigationStack` where the previous screen is still retained.

```text
Stack: Profile(user-1) → Presenter① → Repo①
       Profile(user-2) → Presenter② → Repo②   // separate trees
```

#### Primary pattern: `@Autowired` + graph registration

Register each type with a simple factory. Wire the tree with **`@Autowired` on each type** — not with `r.resolve` inside factories.

**Object graph (what you are building):**

```
ProfilePresenter
├── useCase: ProfileUseCase          ← @Autowired on Presenter
│   └── repository: UserRepository   ← @Autowired on UseCase
└── repository: UserRepository       ← @Autowired on Presenter (second path to the same leaf)
```

**1. Registration** — factories only create the type itself:

```swift
DependencyResolver.shared.register(UserRepository.self, scope: .graph) { _ in UserRepository() }
DependencyResolver.shared.register(ProfileUseCase.self, scope: .graph) { _ in ProfileUseCase() }
DependencyResolver.shared.register(ProfilePresenter.self, scope: .graph) { _ in ProfilePresenter() }
```

**2. Types** — each dependency is an `@Autowired` property on the parent:

```swift
final class UserRepository: AnyObject { /* ... */ }

final class ProfileUseCase: AnyObject {
    @Autowired var repository: UserRepository   // child → leaf
}

final class ProfilePresenter: AnyObject {
    @Autowired var useCase: ProfileUseCase      // parent → child (UseCase is injected here)
    @Autowired var repository: UserRepository   // parent → leaf (shortcut to the same type)
}
```

Nothing is injected in `init`. `ProfilePresenter` does not receive `ProfileUseCase` as a parameter — it gets `useCase` when you **read** `presenter.useCase`.

**3. Usage** — the graph is resolved lazily when properties are accessed:

```swift
var presenter = ProfilePresenter()
// At this point: no DI yet. useCase and repository are not resolved.

// Path A (indirect): Presenter → UseCase → Repository
let viaUseCase = presenter.useCase.repository

// Path B (direct): Presenter → Repository
let direct = presenter.repository

// Same UserRepository instance; its factory ran only once.
// viaUseCase === direct
```

**What happens step by step for `presenter.useCase.repository`:**

| Step | You read | `@Autowired` resolves |
|------|----------|------------------------|
| 1 | `presenter.useCase` | `ProfileUseCase` (created once, cached on `presenter`) |
| 2 | `.repository` on that use case | `UserRepository` (created once, cached on `useCase`) |

**What happens for `presenter.repository`:**

| Step | You read | Result |
|------|----------|--------|
| 3 | `presenter.repository` | Same `UserRepository` as step 2 (graph scope + still held by `useCase`) |

So `ProfileUseCase` enters the graph **only** because `ProfilePresenter` declares `@Autowired var useCase: ProfileUseCase` and you accessed `presenter.useCase`.

Nested graphs (diamond paths, siblings, deeper trees) work the same way: register with `.graph`, declare `@Autowired` on each parent, then read properties. No `r.resolve` inside factories is required.

When nothing strongly references a graph-scoped instance anymore, the next resolve can create a fresh one.

<details>
<summary>Optional: <code>init</code> injection without <code>@Autowired</code></summary>

If a type takes dependencies only through `init` and has no `@Autowired` properties, wire them in the factory with `r.resolve`. Sharing applies **within that single** `resolve(Root.self)` call:

```swift
resolver.register(Branch.self, scope: .graph) { _ in Branch() }
resolver.register(Root.self, scope: .graph) { r in
    Root(
        left: r.resolve(Branch.self),
        right: r.resolve(Branch.self)
    )
}
```

This is not needed when dependencies are declared with `@Autowired`.
</details>

## `@Autowired`

```swift
final class MyViewModel {
    @Autowired var repository: UserRepositoryProtocol
}
```

- Resolves from **`DependencyResolver.shared`** on **first** access
- Caches the result on the owning instance (same property, same instance)
- On **class** owners, starts a graph session keyed by that owner’s identity so nested `@Autowired` / `.graph` types share one tree
- Together with **`.graph` registration**, reading `parent.child.grandchild` shares graph-scoped instances **within that owner’s tree** (not across unrelated screens)

```swift
DependencyResolver.shared.register(HeavyService.self, scope: .graph) { _ in HeavyService() }

final class MyHolder {
    @Autowired var service: HeavyService
}

var holder = MyHolder()
// HeavyService factory not called yet

let service = holder.service  // resolved and cached on this holder
let again = holder.service    // same instance (property cache)

// Another holder while the first still lives → separate graph tree
var other = MyHolder()
let otherService = other.service
// service !== otherService
```

### Recommended usage

| Layer | Suggestion |
|-------|------------|
| ViewController / ViewModel / UseCase | `@Autowired` is fine |
| SwiftUI `View` | `@AutowiredObject` (see below) |
| Testable core logic | Prefer initializer injection |

`@Autowired` implies a shared resolution root (like most property-wrapper DI). For testable core logic, pass dependencies through `init` and keep the container at the composition root.

## SwiftUI

`@Autowired` cannot be used on a `View`. A `View` is a struct, and its property wrapper would need a `mutating` getter, which the non-mutating `body` cannot call. Use `@AutowiredObject` instead:

```swift
import SwiftUI
import LightWeightDI

final class ProfileViewModel: ObservableObject {
    @Published private(set) var users: [User] = []
    @Autowired var useCase: ProfileUseCase      // class owner: @Autowired works
}

struct ProfileView: View {
    @AutowiredObject var viewModel: ProfileViewModel

    var body: some View {
        List(viewModel.users) { Text($0.name) }
            .task { await viewModel.load() }
    }
}
```

- Resolves from **`DependencyResolver.shared`** once per view identity, via `@StateObject`
- The view **owns** the instance, so it lives as long as the view
- Subscribes to `objectWillChange`, so `@Published` changes redraw the body
- `$viewModel.title` gives a `Binding`
- Works with `.weak` scope: resolution happens once, so a transient registration is enough

> **Sharing a view model with child views** is a distribution problem, not a DI problem. Create one instance at the root and pass it down with `.environmentObject` / `.environment`; `@AutowiredObject` gives each view its own instance.

> **Note:** `StateObject` evaluates its autoclosure when SwiftUI renders, not when the wrapper is constructed. Reading `wrappedValue` outside a rendered view (unit tests, plain functions) therefore does not get the memoization a view does. Test the resolved value and the `projectedValue` type, not instance identity.

Pass an explicit instance when you want to bypass the container (previews, tests):

```swift
#Preview {
    ProfileView(viewModel: ProfileViewModel())
}
```

### `@Observable` (iOS 17+)

`@AutowiredObject` requires `ObservableObject`. If the view model uses the Observation framework, mark the injected property:

```swift
@Observable
final class ProfileViewModel {
    @ObservationIgnored @Autowired var useCase: ProfileUseCase
    var users: [User] = []
}
```

`@Observable` turns every stored property into a tracked one, which conflicts with the property wrapper. `@ObservationIgnored` opts it out. This is required by Observation itself, not by this library — Factory's `@Injected` has the same requirement.

For the view, resolve in `init` and store in `@State` (do **not** use `@State private var vm = resolve()` as a default; that re-runs whenever the parent recreates the struct):

```swift
struct ProfileView: View {
    @State private var viewModel: ProfileViewModel

    init() {
        _viewModel = State(
            initialValue: DependencyResolver.shared.resolve(ProfileViewModel.self)
        )
    }

    var body: some View {
        List(viewModel.users) { Text($0.name) }
    }
}
```

### Which wrapper to use

| Situation | Use |
|-----------|-----|
| UIKit `ViewController`, `ViewModel`, `UseCase` | `@Autowired` |
| SwiftUI `View` + `ObservableObject` view model | `@AutowiredObject` |
| SwiftUI `View` + `@Observable` view model | `init` + `@State`, or pass `viewModel` from the parent |
| Plain `struct` (not a view) | Initializer injection |

## Manual resolve

You can resolve without the property wrapper:

```swift
let repo = DependencyResolver.shared.resolve(UserRepositoryProtocol.self)
```

Use this for one-off construction or when you need a new instance every time with `.weak` scope.

## Clearing the container

```swift
DependencyResolver.shared.initialize()
```

Removes all registrations and caches after any in-flight `resolve` on this container completes (0.6.10+). Useful for test teardown or resetting preview/demo state.

## Testing

LightWeightDI is meant to be tested **in parallel** like any other library. `resolve` on a single container is thread-safe; failures in parallel CI almost always come from **one process-wide singleton** (`DependencyResolver.shared`) being `initialize()`d or re-registered while another test is still using it — that is a test-harness choice, not missing locks inside the container.

**Recommended (parallel-safe)**

| Pattern | When |
|---------|------|
| `DependencyResolver()` + `resolve` / `init(resolver:)` | Most unit tests |
| `enum FeatureDI: DIScope` + `@Autowired(FeatureDI.self)` | Feature code; reset `FeatureDI.shared` per test, not global `shared` |
| `@Autowired(resolver: testResolver)` on the SUT | Exercising `@Autowired` without touching `shared` |

```swift
let testResolver = DependencyResolver()
testResolver.register(UserRepositoryProtocol.self, scope: .application) { _ in
    MockUserRepository()
}

let sut = ProfileViewModel(repository: testResolver.resolve(UserRepositoryProtocol.self))
```

**Global `shared` (serialize or isolate in the host app)**

Unqualified `@Autowired` and default `@AutowiredObject` use `DependencyResolver.shared`. If the SUT cannot take an explicit resolver, reset `shared` in `setUp` / `tearDown` **and** turn off parallel execution for those test classes (XCTest test plan / scheme) or use one Swift Testing `@Suite(.serialized)` block.

```swift
func setUp() {
    DependencyResolver.shared.initialize()
    DependencyResolver.shared.register(UserRepositoryProtocol.self, scope: .application) { _ in
        MockUserRepository()
    }
}

func tearDown() {
    DependencyResolver.shared.initialize()
}
```

The package tests follow the same split: scope/graph/concurrency suites use **local** resolvers and run in parallel; one small `@Suite(.serialized)` block only covers unqualified `@Autowired` on `shared` (production default wiring).

```bash
swift test
```

## API reference

| API | Description |
|-----|-------------|
| `DependencyResolver.shared` | Default app-wide container |
| `DependencyResolver()` | Isolated container (tests, modules) |
| `register(_:scope:factory:)` | Register a type with a factory |
| `resolve(_:)` | Resolve a registered type |
| `startGraphSession(id:)` / `endGraphSession()` | Begin / end a graph session for a given owner identity |
| `graphIdentity(for:)` | Stable graph ID for a class owner |
| `initialize()` | Clear registrations and all caches |
| `@Autowired` | Lazy property injection from `shared` |
| `@AutowiredObject` | SwiftUI injection for `ObservableObject` view models |

## Comparison with heavier DI frameworks

LightWeightDI intentionally stays minimal:

- No storyboard integration
- No auto-wiring / reflection
- No child containers or assembly types
- No Swift macros, so there is no `swift-syntax` dependency and no Xcode "Trust & Enable" prompt
- Small API surface: register, resolve, three scopes, property wrappers for UIKit and SwiftUI

If you need feature-rich container hierarchies, consider [Swinject](https://github.com/Swinject/Swinject) or [Factory](https://github.com/hmlongco/Factory). LightWeightDI targets projects that want a few hundred lines of DI without pulling in a larger framework.

## License

MIT — see [LICENSE](LICENSE).
