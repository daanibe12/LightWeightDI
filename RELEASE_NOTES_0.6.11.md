# LightWeightDI 0.6.11

## Summary

Adds **KeyPath-based container resolution** (`DIContainer` + `DIFactory`) on top of the existing `DependencyResolver` / `DIResolverScope` engine while keeping 100% backward compatibility with all existing APIs.

## What's new

### `DIContainer` & `DIFactory`

Define typed dependencies on `DIContainer` or feature-specific containers (`DIResolverScope` or standalone `DependencyResolver` instances):

```swift
final class HomeDI: DIResolverScope {
    static let shared = DependencyResolver()
    static let container = HomeDI()

    var statusUseCase: DIFactory<HomeStatusUseCase> {
        DIFactory(HomeDI.self, scope: .graph) { DefaultHomeStatusUseCase() }
    }

    var viewModel: DIFactory<HomeViewModel> {
        DIFactory(HomeDI.self, scope: .weak) { HomeViewModel() }
    }
}

extension DIContainer {
    var home: HomeDI { HomeDI.container }
}
```

### KeyPath Injection (`@Autowired` / `@AutowiredObject`)

```swift
final class HomeViewModel: ObservableObject {
    @Autowired(\.home.statusUseCase) var statusUseCase: HomeStatusUseCase
}

struct HomeView: View {
    @AutowiredObject(\.home.viewModel) var viewModel: HomeViewModel
    var body: some View { Text("Home") }
}
```

- Unregistered dependencies defined via `DIFactory` are lazily registered via `registerIfAbsent` on first resolve.
- `.weak`, `.application`, and `.graph` (including per-owner diamond deduplication and isolation) work identically to `register(Type.self)`.

### KeyPath Overrides for Tests & Previews

```swift
HomeDI.shared.initialize()
DIContainer.shared.home.statusUseCase.register { MockHomeStatusUseCase() }
// or:
DIContainer.shared.register(\.home.statusUseCase) { MockHomeStatusUseCase() }
// or on a normal resolver:
DependencyResolver.shared.register(\.greeting) { MockGreeting() }
```

## Backward Compatibility

All existing APIs remain unchanged:
- `DependencyResolver.shared.register(Type.self, scope: ...)`
- `@Autowired var service: Service`
- `@Autowired(HomeDI.self) var service: Service`
- `@Autowired(resolver: customResolver) var service: Service`
- `@AutowiredObject var viewModel: ViewModel`

## Installation

```swift
.package(url: "https://github.com/daanibe12/LightWeightDI.git", from: "0.6.11")
```
