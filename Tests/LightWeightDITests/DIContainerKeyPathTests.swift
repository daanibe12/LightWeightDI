import Testing
@testable import LightWeightDI
import Foundation

#if canImport(SwiftUI)
import SwiftUI
#endif
#if canImport(AppKit)
import AppKit
#endif
#if canImport(Observation)
import Observation
#endif

private protocol KeyPathGreetingService {
    var message: String { get }
}

private final class FeatureAGreeting: KeyPathGreetingService {
    let message = "Hello from Feature A"
}

private final class FeatureBGreeting: KeyPathGreetingService {
    let message = "Hello from Feature B"
}

private final class MockGreeting: KeyPathGreetingService {
    let message = "Mock"
}

private final class KeyPathLeaf {
    let id = UUID()
}

private final class KeyPathWeakService {
    let id = UUID()
}

private final class KeyPathDirectScopeBranch {
    @Autowired(KeyPathFeatureA.self) var leaf: KeyPathLeaf
}

private final class KeyPathMixedGraphRoot {
    @Autowired(\.featureA.leaf) var keyPathLeaf: KeyPathLeaf
    @Autowired(KeyPathFeatureA.self) var directBranch: KeyPathDirectScopeBranch
}

private final class KeyPathUseCaseA {
    @Autowired(\.featureA.leaf) var leaf: KeyPathLeaf
}

private final class KeyPathUseCaseB {
    @Autowired(\.featureA.leaf) var leaf: KeyPathLeaf
}

private final class KeyPathDiamondRoot {
    @Autowired(\.featureA.useCaseA) var useCaseA: KeyPathUseCaseA
    @Autowired(\.featureA.useCaseB) var useCaseB: KeyPathUseCaseB
}

private final class KeyPathResolverConsumer {
    let leafFromResolver: KeyPathLeaf
    @Autowired(\.featureA.leaf) var leafFromAutowired: KeyPathLeaf

    init(leafFromResolver: KeyPathLeaf) {
        self.leafFromResolver = leafFromResolver
    }
}

private final class KeyPathNestedFactoryOwner {
    @Autowired(\.featureA.resolverConsumer) var consumer: KeyPathResolverConsumer
    @Autowired(\.featureA.nestedResolveConsumer) var nestedConsumer: KeyPathResolverConsumer
    @Autowired(\.featureA.leaf) var leaf: KeyPathLeaf
}

private final class KeyPathBranchLeft {
    @Autowired(\.featureA.leaf) var leaf: KeyPathLeaf
}

private final class KeyPathBranchRight {
    @Autowired(\.featureA.leaf) var leaf: KeyPathLeaf
}

private final class KeyPathGraphRoot {
    @Autowired(\.featureA.branchLeft) var left: KeyPathBranchLeft
    @Autowired(\.featureA.branchRight) var right: KeyPathBranchRight
}

private final class KeyPathAppSingleton {
    let id = UUID()
}

private final class KeyPathFeatureA: DIScope, DIKeyPathContainer {
    static let shared = DependencyResolver()
    static let container = KeyPathFeatureA()

    var greeting: DIFactory<KeyPathGreetingService> {
        DIFactory(KeyPathFeatureA.self, scope: .weak) { FeatureAGreeting() }
    }

    var leaf: DIFactory<KeyPathLeaf> {
        DIFactory(KeyPathFeatureA.self, scope: .graph) { KeyPathLeaf() }
    }

    var branchLeft: DIFactory<KeyPathBranchLeft> {
        DIFactory(KeyPathFeatureA.self, scope: .weak) { KeyPathBranchLeft() }
    }

    var branchRight: DIFactory<KeyPathBranchRight> {
        DIFactory(KeyPathFeatureA.self, scope: .weak) { KeyPathBranchRight() }
    }

    var singleton: DIFactory<KeyPathAppSingleton> {
        DIFactory(KeyPathFeatureA.self, scope: .application) { KeyPathAppSingleton() }
    }

    var weakService: DIFactory<KeyPathWeakService> {
        DIFactory(KeyPathFeatureA.self, scope: .weak) { KeyPathWeakService() }
    }

    var directScopeBranch: DIFactory<KeyPathDirectScopeBranch> {
        DIFactory(KeyPathFeatureA.self, scope: .weak) { KeyPathDirectScopeBranch() }
    }

    var useCaseA: DIFactory<KeyPathUseCaseA> {
        DIFactory(KeyPathFeatureA.self, scope: .graph) { KeyPathUseCaseA() }
    }

    var useCaseB: DIFactory<KeyPathUseCaseB> {
        DIFactory(KeyPathFeatureA.self, scope: .graph) { KeyPathUseCaseB() }
    }

    var resolverConsumer: DIFactory<KeyPathResolverConsumer> {
        DIFactory(KeyPathFeatureA.self, scope: .weak) { resolver in
            KeyPathFeatureA.container.leaf.ensureRegistered()
            return KeyPathResolverConsumer(leafFromResolver: resolver.resolve(KeyPathLeaf.self))
        }
    }

    var nestedResolveConsumer: DIFactory<KeyPathResolverConsumer> {
        DIFactory(KeyPathFeatureA.self, scope: .weak) {
            KeyPathResolverConsumer(leafFromResolver: DIContainer.shared.featureA.leaf.resolve())
        }
    }
}

private final class KeyPathFeatureB: DIScope {
    static let shared = DependencyResolver()
    static let container = KeyPathFeatureB()

    var greeting: DIFactory<KeyPathGreetingService> {
        DIFactory(KeyPathFeatureB.self, scope: .weak) { FeatureBGreeting() }
    }

    var leaf: DIFactory<KeyPathLeaf> {
        DIFactory(KeyPathFeatureB.self, scope: .graph) { KeyPathLeaf() }
    }
}

#if canImport(SwiftUI)
private final class KeyPathViewModel: ObservableObject {
    @Published var title = "Initial"
    @Autowired(\.featureA.useCaseA) var useCaseA: KeyPathUseCaseA
    @Autowired(\.featureA.useCaseB) var useCaseB: KeyPathUseCaseB
}

private extension KeyPathFeatureA {
    var viewModel: DIFactory<KeyPathViewModel> {
        DIFactory(KeyPathFeatureA.self, scope: .weak) { KeyPathViewModel() }
    }
}

#if canImport(AppKit)
@MainActor
private enum KeyPathRenderCapture {
    static var observedViewModels: [KeyPathViewModel] = []
    static var renderCount = 0
}

private struct KeyPathRenderedView: View {
    @AutowiredObject(\.featureA.viewModel) var viewModel: KeyPathViewModel

    var body: some View {
        let _ = MainActor.assumeIsolated {
            KeyPathRenderCapture.observedViewModels.append(viewModel)
            KeyPathRenderCapture.renderCount += 1
        }
        Text(viewModel.title)
    }
}

@MainActor
private func withKeyPathHostedView<V: View>(_ view: V, perform: (NSWindow) -> Void) {
    let window = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 200, height: 100),
        styleMask: [.titled],
        backing: .buffered,
        defer: false
    )
    window.isReleasedWhenClosed = false
    let hostingView = NSHostingView(rootView: view)
    window.contentView = hostingView
    window.displayIfNeeded()
    hostingView.layoutSubtreeIfNeeded()
    RunLoop.main.run(until: Date().addingTimeInterval(0.05))
    perform(window)
    window.orderOut(nil)
    window.contentView = nil
}
#endif
#endif

#if canImport(Observation)
@available(macOS 14.0, iOS 17.0, tvOS 17.0, *)
@Observable
private final class KeyPathObservableViewModel {
    var title = "Initial"
    @ObservationIgnored @Autowired(\.featureA.useCaseA) var useCaseA: KeyPathUseCaseA
    @ObservationIgnored @Autowired(\.featureA.useCaseB) var useCaseB: KeyPathUseCaseB
}
#endif

private final class KeyPathStandaloneContainer {
    static let resolver = DependencyResolver()
    static let shared = KeyPathStandaloneContainer()

    var leaf: DIFactory<KeyPathLeaf> {
        DIFactory(resolver: Self.resolver, scope: .graph) { KeyPathLeaf() }
    }
}

private final class KeyPathStandaloneOwner {
    @Autowired(\.standalone.leaf) var leafA: KeyPathLeaf
    @Autowired(\.standalone.leaf) var leafB: KeyPathLeaf
}

private typealias CustomHome = KeyPathFeatureA

private final class DirectKeyPathOwner {
    @Autowired(\CustomHome.greeting) var greeting: KeyPathGreetingService
    @Autowired(\CustomHome.useCaseA) var useCaseA: KeyPathUseCaseA
    @Autowired(\.featureA.useCaseB) var useCaseB: KeyPathUseCaseB
}

private extension DIContainer {
    var greeting: DIFactory<KeyPathGreetingService> {
        DIFactory { FeatureAGreeting() }
    }

    var featureA: KeyPathFeatureA { KeyPathFeatureA.container }
    var featureB: KeyPathFeatureB { KeyPathFeatureB.container }
    var standalone: KeyPathStandaloneContainer { KeyPathStandaloneContainer.shared }
}

private final class FeatureAOwner {
    @Autowired(\.featureA.greeting) var greeting: KeyPathGreetingService
    @Autowired(\.featureA.singleton) var singleton: KeyPathAppSingleton
    @Autowired(\.featureA.weakService) var weakService: KeyPathWeakService
}

private final class FeatureBCrossContainerGraphOwner {
    @Autowired(\.featureA.leaf) var leafA: KeyPathLeaf
    @Autowired(\.featureB.leaf) var leafB: KeyPathLeaf
}

private final class FeatureBOwner {
    @Autowired(\.featureB.greeting) var greeting: KeyPathGreetingService
}

private struct ValueTypeOwner {
    @Autowired(\.featureA.greeting) var greeting: KeyPathGreetingService
}

private final class SharedKeyPathOwner {
    @Autowired(\.greeting) var greeting: KeyPathGreetingService
}

private final class SharedClassicOwner {
    @Autowired var greeting: KeyPathGreetingService
}

@Suite(.serialized)
struct DIContainerKeyPathTests {

    private func resetContainers() {
        KeyPathFeatureA.shared.initialize()
        KeyPathFeatureB.shared.initialize()
    }

    @Test func featureContainersResolveIndependentlyViaKeyPath() {
        resetContainers()
        let ownerA = FeatureAOwner()
        let ownerB = FeatureBOwner()

        #expect(ownerA.greeting.message == "Hello from Feature A")
        #expect(ownerB.greeting.message == "Hello from Feature B")
    }

    @Test func applicationScopeReusesSingleInstanceViaKeyPath() {
        resetContainers()
        let owner1 = FeatureAOwner()
        let owner2 = FeatureAOwner()

        #expect(owner1.singleton.id == owner2.singleton.id)
    }

    @Test func graphScopeDeduplicatesWithinOwnerTreeAndIsolatesAcrossOwners() {
        resetContainers()
        let root1 = KeyPathGraphRoot()
        let root2 = KeyPathGraphRoot()

        #expect(root1.left.leaf.id == root1.right.leaf.id)
        #expect(root1.left.leaf.id != root2.left.leaf.id)
    }

    @Test func weakScopeCreatesNewInstancePerOwnerAndDeallocatesWhenReleased() {
        resetContainers()
        let owner1 = FeatureAOwner()
        let owner2 = FeatureAOwner()

        #expect(owner1.weakService !== owner2.weakService)
        #expect(owner1.weakService === owner1.weakService)

        weak var weakRef: KeyPathWeakService?
        do {
            let scopedOwner = FeatureAOwner()
            weakRef = scopedOwner.weakService
            #expect(weakRef != nil)
        }
        #expect(weakRef == nil)
    }

    @Test func graphScopeDeallocatesWhenOwnerIsReleasedAndRecreatesForNewOwner() {
        resetContainers()
        weak var weakLeaf: KeyPathLeaf?
        let firstID: UUID

        do {
            let root = KeyPathGraphRoot()
            let leaf = root.left.leaf
            firstID = leaf.id
            weakLeaf = leaf
            #expect(root.right.leaf === leaf)
        }

        #expect(weakLeaf == nil)

        let nextRoot = KeyPathGraphRoot()
        #expect(nextRoot.left.leaf.id != firstID)
    }

    @Test func graphScopeSharesAcrossKeyPathAndScopeTypeOnSameContainer() {
        resetContainers()
        KeyPathFeatureA.shared.register(KeyPathDirectScopeBranch.self, scope: .weak) {
            KeyPathDirectScopeBranch()
        }

        let root = KeyPathMixedGraphRoot()
        #expect(root.keyPathLeaf.id == root.directBranch.leaf.id)
    }

    @Test func graphScopeIsolatesSameTypeAcrossDifferentFeatureContainers() {
        resetContainers()
        let owner = FeatureBCrossContainerGraphOwner()
        #expect(owner.leafA.id != owner.leafB.id)
    }

    @Test func testOverrideRegistersAndResetsCleanly() {
        resetContainers()
        DIContainer.shared.featureA.greeting.register { MockGreeting() }

        let mocked = FeatureAOwner()
        #expect(mocked.greeting.message == "Mock")

        resetContainers()
        let restored = FeatureAOwner()
        #expect(restored.greeting.message == "Hello from Feature A")
    }

    @Test func registerOnDIContainerViaKeyPath() {
        resetContainers()
        DIContainer.shared.register(\.featureA.greeting) { MockGreeting() }

        let mocked = FeatureAOwner()
        let unaffectedB = FeatureBOwner()
        #expect(mocked.greeting.message == "Mock")
        #expect(unaffectedB.greeting.message == "Hello from Feature B")
    }

    @Test func valueTypeOwnerResolvesViaKeyPath() {
        resetContainers()
        var owner = ValueTypeOwner()
        #expect(owner.greeting.message == "Hello from Feature A")
    }

    #if canImport(SwiftUI)
    @Test func autowiredObjectResolvesViaKeyPath() {
        resetContainers()
        let wrapper = AutowiredObject(\.featureA.viewModel)
        #expect(wrapper.wrappedValue.title == "Initial")
    }

    #if canImport(AppKit)
    @Test @MainActor
    func autowiredObjectViaKeyPathSharesGraphInViewModelAndRedrawsOnPublishedChange() {
        resetContainers()
        KeyPathRenderCapture.observedViewModels = []
        KeyPathRenderCapture.renderCount = 0

        withKeyPathHostedView(KeyPathRenderedView()) { _ in
            #expect(KeyPathRenderCapture.observedViewModels.count >= 1)
            if let vm = KeyPathRenderCapture.observedViewModels.first {
                #expect(vm.useCaseA.leaf.id == vm.useCaseB.leaf.id)
                let initialRenderCount = KeyPathRenderCapture.renderCount
                vm.title = "Updated"
                RunLoop.main.run(until: Date().addingTimeInterval(0.1))
                #expect(KeyPathRenderCapture.renderCount > initialRenderCount)
            }
        }
    }
    #endif
    #endif

    @Test func threeLevelDiamondGraphSharesWithinRootAndIsolatesAcrossSimultaneousRoots() {
        resetContainers()
        let root1 = KeyPathDiamondRoot()
        let root2 = KeyPathDiamondRoot()

        #expect(root1.useCaseA.leaf.id == root1.useCaseB.leaf.id)
        #expect(root2.useCaseA.leaf.id == root2.useCaseB.leaf.id)
        #expect(root1.useCaseA.leaf.id != root2.useCaseA.leaf.id)
    }

    @Test func nestedResolverAndDIFactoryResolveShareGraphTreeWithOwner() {
        resetContainers()
        let owner = KeyPathNestedFactoryOwner()
        let rootLeafID = owner.leaf.id

        #expect(owner.consumer.leafFromResolver.id == rootLeafID)
        #expect(owner.consumer.leafFromAutowired.id == rootLeafID)
        #expect(owner.nestedConsumer.leafFromResolver.id == rootLeafID)
        #expect(owner.nestedConsumer.leafFromAutowired.id == rootLeafID)
    }

    @Test func registerScopeOverrideChangesWeakToApplication() {
        resetContainers()
        DIContainer.shared.register(\.featureA.greeting, scope: .application) { MockGreeting() }

        let owner1 = FeatureAOwner()
        let owner2 = FeatureAOwner()
        #expect((owner1.greeting as AnyObject) === (owner2.greeting as AnyObject))
    }

    @Test func manualPropertyAssignmentOverridesOnlyThatOwner() {
        resetContainers()
        let owner1 = FeatureAOwner()
        let owner2 = FeatureAOwner()

        owner1.greeting = MockGreeting()
        #expect(owner1.greeting.message == "Mock")
        #expect(owner2.greeting.message == "Hello from Feature A")
    }

    @Test func standaloneCustomResolverSupportsGraphViaKeyPath() {
        KeyPathStandaloneContainer.resolver.initialize()
        let owner1 = KeyPathStandaloneOwner()
        let owner2 = KeyPathStandaloneOwner()

        #expect(owner1.leafA.id == owner1.leafB.id)
        #expect(owner1.leafA.id != owner2.leafA.id)
    }

    #if canImport(Observation)
    @available(macOS 14.0, iOS 17.0, tvOS 17.0, *)
    @Test func observableViewModelSharesGraphViaKeyPath() {
        resetContainers()
        let vm1 = KeyPathObservableViewModel()
        let vm2 = KeyPathObservableViewModel()

        #expect(vm1.useCaseA.leaf.id == vm1.useCaseB.leaf.id)
        #expect(vm1.useCaseA.leaf.id != vm2.useCaseA.leaf.id)
    }
    #endif

    @Test func concurrentKeyPathResolutionIsThreadSafe() async {
        resetContainers()
        let singletonIDs = await withTaskGroup(of: UUID.self, returning: [UUID].self) { group in
            for _ in 0..<50 {
                group.addTask {
                    let owner = FeatureAOwner()
                    return owner.singleton.id
                }
            }
            var ids: [UUID] = []
            for await id in group { ids.append(id) }
            return ids
        }
        #expect(Set(singletonIDs).count == 1)

        let graphPairs = await withTaskGroup(of: (UUID, UUID).self, returning: [(UUID, UUID)].self) { group in
            for _ in 0..<50 {
                group.addTask {
                    let root = KeyPathDiamondRoot()
                    return (root.useCaseA.leaf.id, root.useCaseB.leaf.id)
                }
            }
            var pairs: [(UUID, UUID)] = []
            for await pair in group { pairs.append(pair) }
            return pairs
        }
        #expect(graphPairs.allSatisfy { $0.0 == $0.1 })
        #expect(Set(graphPairs.map(\.0)).count == 50)
    }

    @Test func directKeyPathContainerAndTypealiasShareGraphWithDIContainer() {
        resetContainers()
        let owner1 = DirectKeyPathOwner()
        let owner2 = DirectKeyPathOwner()

        #expect(owner1.greeting.message == "Hello from Feature A")
        #expect(owner1.useCaseA.leaf.id == owner1.useCaseB.leaf.id)
        #expect(owner1.useCaseA.leaf.id != owner2.useCaseA.leaf.id)

        #if canImport(SwiftUI)
        let vmWrapper = AutowiredObject(\CustomHome.viewModel)
        #expect(vmWrapper.wrappedValue.title == "Initial")
        #endif
    }

    @Test func directContainerOverrideIsolatesFromOtherContainers() {
        resetContainers()
        KeyPathFeatureA().greeting.register { MockGreeting() }

        let directOwner = DirectKeyPathOwner()
        let unaffectedB = FeatureBOwner()
        #expect(directOwner.greeting.message == "Mock")
        #expect(unaffectedB.greeting.message == "Hello from Feature B")
    }
}

extension DependencyResolverSharedIsolationTests {
    @Suite(.serialized)
    struct DIContainerSharedKeyPathTests {
        @Test func registerOnDependencyResolverViaTopLevelKeyPath() {
            DependencyResolver.shared.initialize()
            defer { DependencyResolver.shared.initialize() }

            let defaultOwner = SharedKeyPathOwner()
            #expect(defaultOwner.greeting.message == "Hello from Feature A")

            DependencyResolver.shared.register(\.greeting) { FeatureBGreeting() }
            let overriddenOwner = SharedKeyPathOwner()
            #expect(overriddenOwner.greeting.message == "Hello from Feature B")
        }

        @Test func keyPathAndClassicRegistrationOverrideEachOtherBidirectionally() {
            DependencyResolver.shared.initialize()
            defer { DependencyResolver.shared.initialize() }

            // 1. KeyPath @Autowired(\.greeting) overridden by classic register(Type.self)
            DependencyResolver.shared.register(KeyPathGreetingService.self) { MockGreeting() }
            let keyPathOwner = SharedKeyPathOwner()
            #expect(keyPathOwner.greeting.message == "Mock")

            // 2. Classic register(Type.self) + @Autowired overridden by DIContainer.shared.register(\.greeting)
            DependencyResolver.shared.initialize()
            DependencyResolver.shared.register(KeyPathGreetingService.self) { FeatureAGreeting() }
            DIContainer.shared.register(\.greeting) { FeatureBGreeting() }
            let classicOwner = SharedClassicOwner()
            #expect(classicOwner.greeting.message == "Hello from Feature B")
        }
    }
}
