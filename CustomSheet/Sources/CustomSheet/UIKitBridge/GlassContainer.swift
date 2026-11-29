//
//  GlassContainer.swift
//  CustomSheet
//
//  Created by Leonardo Rossi on 17/12/25.
//  Copyright (C) 2026 Leonardo Rossi
//  SPDX-License-Identifier: GPL-3.0-or-later
//

import SwiftUI
import ObjectiveC

public struct SheetCornerRadii: Equatable {
    var tl: CGFloat
    var tr: CGFloat
    var bl: CGFloat
    var br: CGFloat
    
    public init(tl: CGFloat, tr: CGFloat, bl: CGFloat, br: CGFloat) {
        self.tl = tl
        self.tr = tr
        self.bl = bl
        self.br = br
    }
    
    public init (all: CGFloat) {
        self.tl = all
        self.tr = all
        self.bl = all
        self.br = all
    }
}

public enum GlassEffectStyle {
    case regular
    case clear
    
    @available(iOS 26, *)
    var glassStyle: UIGlassEffect.Style {
        switch self {
        case .regular: return .regular
        case .clear: return .clear
        }
    }
}

final class GlassContainerView: UIView {
    private let shadowView = UIView()
    private let glassView = UIVisualEffectView()
    
    var cornerRadii: SheetCornerRadii = .init(all: 0)
    var style: GlassEffectStyle = .regular { didSet { updateAppearance() } }
    var tint: UIColor? = nil { didSet { updateAppearance() } }
    var isEnabled = true { didSet { updateAppearance() } }
    var resetTrigger: Int = 0 { didSet { resetEffect() } }
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }
    
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    
    private func setup() {
        if #unavailable(iOS 26) {
            shadowView.backgroundColor = .clear
            shadowView.layer.shadowColor = UIColor.black.cgColor
            shadowView.layer.shadowOffset = CGSize(width: 0, height: 0)
            shadowView.layer.shadowRadius = 2
            addSubview(shadowView)
        }
        
        addSubview(glassView)
        glassView.clipsToBounds = true
        
        if #available(iOS 26, *) {
            registerForTraitChanges([UITraitActiveAppearance.self, UITraitUserInterfaceStyle.self]) { (self: GlassContainerView, _) in
                UIView.animate(withDuration: 0.25, delay: 0, options: [.allowUserInteraction, .beginFromCurrentState]) {
                    self.updateEffect()
                }
            }
        } else {
            registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: GlassContainerView, _) in
                self.updateAppearance()
            }
        }
        updateAppearance()
    }
    
    override func layoutSubviews() {
        super.layoutSubviews()
        
        if #unavailable(iOS 26) { shadowView.frame = bounds }
        glassView.frame = bounds
        
        if #unavailable(iOS 26) {
            applyCornerMask()
            updateShadowPath()
        }
    }
    
    private func updateAppearance() {
        updateEffect()
        if #unavailable(iOS 26) { updateShadow() }
    }
    
    private func updateEffect() {
        if isEnabled {
            if #available(iOS 26, *) {
                let effect = UIGlassEffect(style: style.glassStyle)
                effect.isInteractive = true
                effect.tintColor = tint
                glassView.effect = effect
            } else {
                glassView.effect = nil
                glassView.backgroundColor = traitCollection.userInterfaceStyle == .dark ?
                    .secondarySystemBackground :
                    .systemBackground
            }
        } else {
            glassView.effect = nil
        }
    }
    
    private func updateShadow() {
        let shouldShowShadow = traitCollection.userInterfaceStyle != .dark
        UIView.animate(withDuration: 0.2) {
            self.shadowView.layer.shadowOpacity = shouldShowShadow ? 0.1 : 0.0
        }
    }
    
    private func resetEffect() {
        glassView.effect = nil
        DispatchQueue.main.async { self.updateEffect() }
    }
    
    var contentView: UIView { return glassView.contentView }

    func applyLiveCorners(_ radii: SheetCornerRadii) {
        let changed = abs(cornerRadii.tl - radii.tl) > 0.001
            || abs(cornerRadii.tr - radii.tr) > 0.001
            || abs(cornerRadii.bl - radii.bl) > 0.001
            || abs(cornerRadii.br - radii.br) > 0.001
        guard changed else { return }
        cornerRadii = radii
        if #available(iOS 26, *) {
            applyCorners(animated: false, duration: 0)
        } else {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            applyCornerMask()
            updateShadowPath()
            CATransaction.commit()
        }
    }
    
    func applyCorners(animated: Bool, duration: TimeInterval, useSpring: Bool = false) {
        let block = {
            if #available(iOS 26, *) {
                let corners: UICornerConfiguration = .corners(
                    topLeftRadius: .fixed(self.cornerRadii.tl),
                    topRightRadius: .fixed(self.cornerRadii.tr),
                    bottomLeftRadius: .fixed(self.cornerRadii.bl),
                    bottomRightRadius: .fixed(self.cornerRadii.br)
                )
                if self.glassView.cornerConfiguration != corners {
                    self.glassView.cornerConfiguration = corners
                }
            } else {
                self.applyCornerMask()
                self.updateShadowPath()
            }
        }
        
        if animated {
            if useSpring {
                if #available(iOS 17.0, *) {
                    UIView.animate(springDuration: duration, bounce: 0, initialSpringVelocity: 0, delay: 0, options: [.allowUserInteraction], animations: block)
                } else {
                    UIView.animate(withDuration: duration, delay: 0, usingSpringWithDamping: 0.95, initialSpringVelocity: 0, options: [.allowUserInteraction], animations: block)
                }
            } else {
                UIView.animate(withDuration: duration, animations: block)
            }
        } else { block() }
    }
    
    private func applyCornerMask() {
        let maxRadius = max(cornerRadii.tl, cornerRadii.tr, cornerRadii.bl, cornerRadii.br)
        
        var maskedCorners: CACornerMask = []
        if cornerRadii.tl > 0 { maskedCorners.insert(.layerMinXMinYCorner) }
        if cornerRadii.tr > 0 { maskedCorners.insert(.layerMaxXMinYCorner) }
        if cornerRadii.bl > 0 { maskedCorners.insert(.layerMinXMaxYCorner) }
        if cornerRadii.br > 0 { maskedCorners.insert(.layerMaxXMaxYCorner) }
        
        glassView.layer.cornerRadius = maxRadius
        glassView.layer.maskedCorners = maskedCorners
    }
    
    private func updateShadowPath() {
        var rectCorners: UIRectCorner = []
        let masked = glassView.layer.maskedCorners
        if masked.contains(.layerMinXMinYCorner) { rectCorners.insert(.topLeft) }
        if masked.contains(.layerMaxXMinYCorner) { rectCorners.insert(.topRight) }
        if masked.contains(.layerMinXMaxYCorner) { rectCorners.insert(.bottomLeft) }
        if masked.contains(.layerMaxXMaxYCorner) { rectCorners.insert(.bottomRight) }
        
        shadowView.layer.shadowPath = UIBezierPath(
            roundedRect: bounds,
            byRoundingCorners: rectCorners,
            cornerRadii: CGSize(width: glassView.layer.cornerRadius, height: glassView.layer.cornerRadius)
        ).cgPath
    }
}

nonisolated(unsafe) private var verticalSafeAreaStripKey: UInt8 = 0

@MainActor
final class SheetSafeAreaContext {
    weak var glassContainer: UIView?
    weak var hostedView: UIView?
    var finalBottomPadding: CGFloat = 0
}

@MainActor
enum VerticalSafeAreaBottomMode {
    case none
    case zero
    case lockedNavigation
    case lockedViewController
    case lockedScrollView
    case lockedToolbar
}

@MainActor
private final class VerticalSafeAreaStripConfig: NSObject {
    var stripTop: Bool
    var bottomMode: VerticalSafeAreaBottomMode
    weak var context: SheetSafeAreaContext?
    weak var navigationController: UINavigationController?
    weak var viewController: UIViewController?

    init(
        stripTop: Bool,
        bottomMode: VerticalSafeAreaBottomMode,
        context: SheetSafeAreaContext?,
        navigationController: UINavigationController? = nil,
        viewController: UIViewController? = nil
    ) {
        self.stripTop = stripTop
        self.bottomMode = bottomMode
        self.context = context
        self.navigationController = navigationController
        self.viewController = viewController
    }
}

@MainActor
private final class SheetKeyboardTracker {
    static let shared = SheetKeyboardTracker()
    private(set) var screenFrame: CGRect = .zero

    private init() {
        NotificationCenter.default.addObserver(
            forName: UIResponder.keyboardWillChangeFrameNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let endFrame = (notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue ?? .zero
            MainActor.assumeIsolated {
                self?.screenFrame = endFrame
            }
        }
        NotificationCenter.default.addObserver(
            forName: UIResponder.keyboardWillHideNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.screenFrame = .zero
            }
        }
    }

    func bottomOverlap(for view: UIView, finalBottomPadding: CGFloat) -> CGFloat {
        guard !screenFrame.isEmpty,
              let window = view.window,
              let screen = window.windowScene?.screen else {
            return 0
        }
        let kbInWindow = window.convert(screenFrame, from: screen.coordinateSpace)
        let intersected = kbInWindow.intersection(window.bounds)
        guard !intersected.isNull, intersected.height > 0 else { return 0 }
        let restingMaxY = window.bounds.maxY - finalBottomPadding
        return max(0, restingMaxY - intersected.minY)
    }
}

@MainActor
enum SheetVerticalSafeAreaStripper {
    nonisolated(unsafe) private static var swizzledClasses: Set<ObjectIdentifier> = []

    static func attach(
        to view: UIView,
        stripTop: Bool,
        bottomMode: VerticalSafeAreaBottomMode,
        context: SheetSafeAreaContext?,
        navigationController: UINavigationController? = nil,
        viewController: UIViewController? = nil
    ) {
        if let existing = objc_getAssociatedObject(view, &verticalSafeAreaStripKey) as? VerticalSafeAreaStripConfig {
            existing.stripTop = stripTop
            existing.bottomMode = bottomMode
            if let context {
                existing.context = context
            }
            if let navigationController {
                existing.navigationController = navigationController
            }
            if let viewController {
                existing.viewController = viewController
            }
            return
        }
        _ = SheetKeyboardTracker.shared
        objc_setAssociatedObject(
            view,
            &verticalSafeAreaStripKey,
            VerticalSafeAreaStripConfig(
                stripTop: stripTop,
                bottomMode: bottomMode,
                context: context,
                navigationController: navigationController,
                viewController: viewController
            ),
            .OBJC_ASSOCIATION_RETAIN_NONATOMIC
        )
        swizzleIfNeeded(type(of: view))
    }

    static func attachNavigationDescendants(in rootController: UIViewController, context: SheetSafeAreaContext? = nil) {
        if let nav = rootController as? UINavigationController {
            attachToNavigationController(nav, context: context)
            return
        }
        for child in rootController.children {
            attachNavigationDescendants(in: child, context: context)
        }
    }

    static func attachToNavigationController(_ nav: UINavigationController, context: SheetSafeAreaContext? = nil) {
        let resolvedContext = context ?? nav.viewIfLoaded.flatMap { findContext(for: $0) }
        if let navView = nav.viewIfLoaded {
            attach(
                to: navView,
                stripTop: false,
                bottomMode: .lockedNavigation,
                context: resolvedContext,
                navigationController: nav
            )
            attachToolbars(in: navView, nav: nav, context: resolvedContext)
            attachScrollViews(in: navView, nav: nav, vc: nil, context: resolvedContext)
        }
        for vc in nav.viewControllers {
            if let vcView = vc.viewIfLoaded {
                attach(
                    to: vcView,
                    stripTop: false,
                    bottomMode: .lockedViewController,
                    context: resolvedContext,
                    navigationController: nav,
                    viewController: vc
                )
                attachScrollViews(in: vcView, nav: nav, vc: vc, context: resolvedContext)
            }
        }
    }

    private static func findContext(for view: UIView) -> SheetSafeAreaContext? {
        var current: UIView? = view
        while let node = current {
            if let config = objc_getAssociatedObject(node, &verticalSafeAreaStripKey) as? VerticalSafeAreaStripConfig,
               let context = config.context {
                return context
            }
            current = node.superview
        }
        return nil
    }

    private static func attachToolbars(in root: UIView, nav: UINavigationController, context: SheetSafeAreaContext?) {
        if root is UIToolbar {
            attach(
                to: root,
                stripTop: false,
                bottomMode: .lockedToolbar,
                context: context,
                navigationController: nav
            )
        }
        for subview in root.subviews {
            attachToolbars(in: subview, nav: nav, context: context)
        }
    }

    private static func attachScrollViews(
        in root: UIView,
        nav: UINavigationController,
        vc: UIViewController?,
        context: SheetSafeAreaContext?
    ) {
        if root is UIScrollView {
            attach(
                to: root,
                stripTop: false,
                bottomMode: .lockedScrollView,
                context: context,
                navigationController: nav,
                viewController: vc
            )
        }
        for subview in root.subviews {
            attachScrollViews(in: subview, nav: nav, vc: vc, context: context)
        }
    }

    private static func restingBottomSafeArea(for view: UIView, context: SheetSafeAreaContext?) -> CGFloat {
        guard let window = view.window else { return 0 }
        let finalBottomPadding = context?.finalBottomPadding ?? 0
        return max(0, window.safeAreaInsets.bottom - finalBottomPadding)
    }

    private static func lockedViewControllerBottom(
        for view: UIView,
        nav: UINavigationController?,
        vc: UIViewController?,
        context: SheetSafeAreaContext?
    ) -> CGFloat {
        let finalBottomPadding = context?.finalBottomPadding ?? 0
        let restingBottom = restingBottomSafeArea(for: view, context: context)
        let kbOverlap = SheetKeyboardTracker.shared.bottomOverlap(for: view, finalBottomPadding: finalBottomPadding)
        let additionalBottom = vc?.additionalSafeAreaInsets.bottom ?? 0

        var toolbarCoverage: CGFloat = 0
        if let nav,
           !nav.isToolbarHidden,
           let navView = nav.viewIfLoaded,
           let toolbar = nav.toolbar,
           toolbar.superview != nil,
           !toolbar.isHidden,
           toolbar.frame.height > 0 {
            let toolbarMinYInNav = navView.convert(CGPoint(x: 0, y: toolbar.bounds.minY), from: toolbar).y
            toolbarCoverage = max(0, navView.bounds.maxY - toolbarMinYInNav)
        }

        return max(restingBottom + additionalBottom, toolbarCoverage, kbOverlap)
    }

    private static func swizzleIfNeeded(_ viewClass: UIView.Type) {
        var ancestor: AnyClass? = viewClass
        while let current = ancestor {
            if swizzledClasses.contains(ObjectIdentifier(current)) {
                return
            }
            if current == UIView.self { break }
            ancestor = class_getSuperclass(current)
        }

        let sel = #selector(getter: UIView.safeAreaInsets)
        guard let method = class_getInstanceMethod(viewClass, sel) else { return }

        typealias SafeAreaIMP = @convention(c) @Sendable (UIView, Selector) -> UIEdgeInsets
        let originalImp = method_getImplementation(method)
        let originalGetter = unsafeBitCast(originalImp, to: SafeAreaIMP.self)

        let block: @convention(block) (UIView) -> UIEdgeInsets = { view in
            MainActor.assumeIsolated {
                var insets = originalGetter(view, sel)
                if let config = objc_getAssociatedObject(view, &verticalSafeAreaStripKey) as? VerticalSafeAreaStripConfig {
                    if config.stripTop {
                        insets.top = 0
                    }
                    switch config.bottomMode {
                    case .none:
                        break
                    case .zero:
                        insets.bottom = 0
                    case .lockedNavigation:
                        let finalBottomPadding = config.context?.finalBottomPadding ?? 0
                        let restingBottom = restingBottomSafeArea(for: view, context: config.context)
                        let kbOverlap = SheetKeyboardTracker.shared.bottomOverlap(
                            for: view,
                            finalBottomPadding: finalBottomPadding
                        )
                        insets.bottom = max(restingBottom, kbOverlap)
                    case .lockedViewController:
                        insets.bottom = lockedViewControllerBottom(
                            for: view,
                            nav: config.navigationController,
                            vc: config.viewController,
                            context: config.context
                        )
                    case .lockedToolbar:
                        let restingBottom = restingBottomSafeArea(for: view, context: config.context)
                        if let navView = config.navigationController?.viewIfLoaded,
                           view.isDescendant(of: navView) {
                            let maxYInNav = navView.convert(CGPoint(x: 0, y: view.bounds.maxY), from: view).y
                            let distanceFromNavBottom = max(0, navView.bounds.maxY - maxYInNav)
                            insets.bottom = max(0, restingBottom - distanceFromNavBottom)
                        } else {
                            insets.bottom = restingBottom
                        }
                    case .lockedScrollView:
                        let refBottom: CGFloat
                        let refView: UIView?
                        if let vc = config.viewController, let vcView = vc.viewIfLoaded, view.isDescendant(of: vcView) {
                            refView = vcView
                            refBottom = lockedViewControllerBottom(
                                for: vcView,
                                nav: config.navigationController,
                                vc: vc,
                                context: config.context
                            )
                        } else if let nav = config.navigationController, let navView = nav.viewIfLoaded, view.isDescendant(of: navView) {
                            refView = navView
                            let finalBottomPadding = config.context?.finalBottomPadding ?? 0
                            let restingBottom = restingBottomSafeArea(for: navView, context: config.context)
                            let kbOverlap = SheetKeyboardTracker.shared.bottomOverlap(
                                for: navView,
                                finalBottomPadding: finalBottomPadding
                            )
                            refBottom = max(restingBottom, kbOverlap)
                        } else {
                            refView = nil
                            refBottom = restingBottomSafeArea(for: view, context: config.context)
                        }
                        if let refView {
                            let maxYInRef = refView.convert(CGPoint(x: 0, y: view.bounds.maxY), from: view).y
                            let distanceFromRefBottom = max(0, refView.bounds.maxY - maxYInRef)
                            insets.bottom = max(0, refBottom - distanceFromRefBottom)
                        } else {
                            insets.bottom = refBottom
                        }
                    }
                }
                return insets
            }
        }

        swizzledClasses.insert(ObjectIdentifier(viewClass))
        let newImp = imp_implementationWithBlock(block)
        if !class_addMethod(viewClass, sel, newImp, method_getTypeEncoding(method)) {
            method_setImplementation(method, newImp)
        }
    }
}

final class SheetHostingController<Content: View>: UIHostingController<Content> {}

final class GlassHostContainerController: UIViewController {
    weak var glassContainer: GlassContainerView? {
        didSet {
            safeAreaContext.glassContainer = glassContainer
        }
    }
    weak var hostedView: UIView? {
        didSet {
            safeAreaContext.hostedView = hostedView
        }
    }
    weak var hostingViewController: UIViewController?
    let safeAreaContext = SheetSafeAreaContext()
    var finalBottomPadding: CGFloat = 0 {
        didSet {
            guard abs(oldValue - finalBottomPadding) > 0.5 else { return }
            safeAreaContext.finalBottomPadding = finalBottomPadding
            hostedView?.setNeedsLayout()
        }
    }
    var horizontalExpansion: CGFloat = 0 {
        didSet {
            guard oldValue != horizontalExpansion else { return }
            layoutHostedView()
        }
    }
    var fixedContentHeight: CGFloat = 0 {
        didSet {
            guard abs(oldValue - fixedContentHeight) > 0.5 else { return }
            layoutHostedView()
        }
    }
    var onLiveHeightChange: ((CGFloat) -> Void)?
    var isApplyingSetup: Bool = false
    private(set) var lastReportedHeight: CGFloat = -1

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        layoutHostedView()
    }

    func layoutHostedView(forceGlassLayout: Bool = false) {
        guard let glassContainer, let hostedView else { return }
        let containerBounds = view.bounds
        if glassContainer.frame != containerBounds {
            glassContainer.frame = containerBounds
            if forceGlassLayout {
                glassContainer.layoutIfNeeded()
            }
        } else if forceGlassLayout {
            glassContainer.layoutIfNeeded()
        }
        let targetHeight = max(
            containerBounds.height,
            fixedContentHeight > 0 ? fixedContentHeight : containerBounds.height
        )
        let targetFrame = CGRect(
            x: -horizontalExpansion,
            y: 0,
            width: containerBounds.width + (horizontalExpansion * 2),
            height: targetHeight
        )
        if hostedView.frame != targetFrame {
            hostedView.frame = targetFrame
        }
        if let hostingViewController {
            SheetVerticalSafeAreaStripper.attachNavigationDescendants(
                in: hostingViewController,
                context: safeAreaContext
            )
        }
        if !isApplyingSetup,
           containerBounds.height > 0,
           let onLiveHeightChange,
           abs(containerBounds.height - lastReportedHeight) > 0.01 {
            lastReportedHeight = containerBounds.height
            onLiveHeightChange(containerBounds.height)
        }
    }
}

@MainActor
final class GlassContainerRef {
    weak var glass: GlassContainerView?

    func applyLiveCorners(_ radii: SheetCornerRadii) {
        glass?.applyLiveCorners(radii)
    }
}

public struct GlassContainer<Content: View>: UIViewControllerRepresentable {
    var radii: SheetCornerRadii
    var style: GlassEffectStyle = .regular
    var tint: Color? = nil
    var animationDuration: TimeInterval = 0.2
    var useSpring: Bool = false
    var isEnabled: Bool = true
    var isDragging: Bool = false
    var resetGlassEffect: Int = 0
    var fixedContentHeight: CGFloat = 0
    var horizontalContentExpansion: CGFloat = 0
    var finalBottomPadding: CGFloat = 0
    var glassRef: GlassContainerRef? = nil
    var onLiveHeightChange: ((CGFloat) -> Void)? = nil
    private let content: Content
    
    public init(
        radii: SheetCornerRadii,
        style: GlassEffectStyle = .regular,
        tint: Color? = nil,
        animationDuration: TimeInterval = 0.2,
        useSpring: Bool = false,
        isEnabled: Bool = true,
        isDragging: Bool = false,
        resetGlassEffect: Int = 0,
        fixedContentHeight: CGFloat = 0,
        horizontalContentExpansion: CGFloat = 0,
        finalBottomPadding: CGFloat = 0,
        onLiveHeightChange: ((CGFloat) -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.init(
            radii: radii,
            style: style,
            tint: tint,
            animationDuration: animationDuration,
            useSpring: useSpring,
            isEnabled: isEnabled,
            isDragging: isDragging,
            resetGlassEffect: resetGlassEffect,
            fixedContentHeight: fixedContentHeight,
            horizontalContentExpansion: horizontalContentExpansion,
            finalBottomPadding: finalBottomPadding,
            glassRef: nil,
            onLiveHeightChange: onLiveHeightChange,
            content: content
        )
    }

    init(
        radii: SheetCornerRadii,
        style: GlassEffectStyle = .regular,
        tint: Color? = nil,
        animationDuration: TimeInterval = 0.2,
        useSpring: Bool = false,
        isEnabled: Bool = true,
        isDragging: Bool = false,
        resetGlassEffect: Int = 0,
        fixedContentHeight: CGFloat = 0,
        horizontalContentExpansion: CGFloat = 0,
        finalBottomPadding: CGFloat = 0,
        glassRef: GlassContainerRef? = nil,
        onLiveHeightChange: ((CGFloat) -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.radii = radii
        self.style = style
        self.tint = tint
        self.animationDuration = animationDuration
        self.useSpring = useSpring
        self.isEnabled = isEnabled
        self.isDragging = isDragging
        self.resetGlassEffect = resetGlassEffect
        self.fixedContentHeight = fixedContentHeight
        self.horizontalContentExpansion = horizontalContentExpansion
        self.finalBottomPadding = finalBottomPadding
        self.glassRef = glassRef
        self.onLiveHeightChange = onLiveHeightChange
        self.content = content()
    }
    
    public func makeUIViewController(context: Context) -> UIViewController {
        let controller = GlassHostContainerController()
        controller.safeAreaContext.finalBottomPadding = finalBottomPadding
        
        let glassContainer = GlassContainerView()
        glassContainer.cornerRadii = radii
        glassContainer.style = style
        if let tint { glassContainer.tint = UIColor(tint) }
        glassContainer.isEnabled = isEnabled
        glassContainer.resetTrigger = resetGlassEffect
        glassContainer.applyCorners(animated: false, duration: 0)
        
        controller.view.addSubview(glassContainer)
        glassContainer.frame = controller.view.bounds
        glassContainer.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        
        let hosting = SheetHostingController(rootView: content)
        hosting.view.backgroundColor = .clear
        hosting.view.insetsLayoutMarginsFromSafeArea = false
        hosting.safeAreaRegions = [.container]
        hosting.traitOverrides.userInterfaceLevel = .elevated
        SheetVerticalSafeAreaStripper.attach(
            to: hosting.view,
            stripTop: true,
            bottomMode: .zero,
            context: controller.safeAreaContext
        )
        
        glassContainer.contentView.addSubview(hosting.view)
        controller.isApplyingSetup = true
        controller.glassContainer = glassContainer
        controller.hostedView = hosting.view
        controller.hostingViewController = hosting
        controller.finalBottomPadding = finalBottomPadding
        controller.fixedContentHeight = fixedContentHeight
        controller.horizontalExpansion = horizontalContentExpansion
        controller.onLiveHeightChange = onLiveHeightChange
        controller.layoutHostedView(forceGlassLayout: true)
        controller.isApplyingSetup = false
        
        controller.addChild(hosting)
        hosting.didMove(toParent: controller)
        
        context.coordinator.glassContainer = glassContainer
        context.coordinator.hostingController = hosting
        glassRef?.glass = glassContainer
        
        return controller
    }
    
    public func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
        let shouldAnimate = (context.transaction.animation != nil)
        if let hostController = uiViewController as? GlassHostContainerController {
            hostController.isApplyingSetup = true
            hostController.onLiveHeightChange = onLiveHeightChange
            hostController.finalBottomPadding = finalBottomPadding
            hostController.fixedContentHeight = fixedContentHeight
            hostController.horizontalExpansion = horizontalContentExpansion
            hostController.isApplyingSetup = false
        }
        if let glass = context.coordinator.glassContainer {
            glassRef?.glass = glass
            if glassRef == nil {
                let radiiChanged = glass.cornerRadii != radii
                if radiiChanged {
                    glass.cornerRadii = radii
                    glass.applyCorners(animated: shouldAnimate, duration: animationDuration, useSpring: useSpring)
                }
            }
            if glass.style != style { glass.style = style }
            
            let newTint = tint.map { UIColor($0) }
            if glass.tint != newTint { glass.tint = newTint }
            
            let enabledChanged = glass.isEnabled != isEnabled
            if enabledChanged {
                glass.isEnabled = isEnabled
            }
            
            if glass.resetTrigger != resetGlassEffect { glass.resetTrigger = resetGlassEffect }
            
            if !isDragging || enabledChanged {
                var transaction = Transaction(animation: nil)
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    context.coordinator.hostingController?.rootView = content
                }
            }
        }
    }
    
    public func makeCoordinator() -> Coordinator {
        Coordinator()
    }
    
    public class Coordinator {
        weak var glassContainer: GlassContainerView?
        weak var hostingController: UIHostingController<Content>?
    }
}
