import AppKit
import SceneKit
import simd

private struct SavedTree: Codable, Equatable {
    let x: Double
    let y: Double
    let yaw: Float
    let items: [Attachment]
    let lightMode: LightMode?
    let sizePercent: Double?
}

private struct DropLocation {
    let point: V3
    let normal: V3
    let marker: CGPoint
}

private struct OrnamentDrag {
    let kind: Ornament
    let original: Attachment?
    var destination: DropLocation?
    var sprite: OrnamentSprite?
}

private enum DesktopDrag {
    case tree(pointer: CGPoint, start: CGPoint)
    case ornament(OrnamentDrag)
}

private final class DesktopWindow: NSWindow {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

private final class DesktopSurface: NSView {
    weak var controller: DesktopTree?

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let hit = super.hitTest(point) else { return nil }
        return hit is HoverButton ? hit : self
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { controller?.press(event) }
    override func mouseDragged(with event: NSEvent) { controller?.drag(event) }
    override func mouseUp(with event: NSEvent) { controller?.release(event) }
    override func scrollWheel(with event: NSEvent) { controller?.scroll(event) }
    override func rightMouseDown(with event: NSEvent) { controller?.contextMenu(event) }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { draggingUpdated(sender) }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        let operation: NSDragOperation = sender.draggingSourceOperationMask.contains(.link) ? .link : .copy
        guard sender.draggingPasteboard.canReadObject(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]),
              sender.draggingSourceOperationMask.contains(operation) else {
            controller?.clearFileDrag()
            return []
        }
        return controller?.updateFileDrag(at: convert(sender.draggingLocation, from: nil)) == true ? operation : []
    }

    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool {
        !draggingUpdated(sender).isEmpty
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        controller?.addFileShortcuts(FileShortcut.fileURLs(from: sender.draggingPasteboard),
                                     at: convert(sender.draggingLocation, from: nil)) ?? false
    }

    override func draggingExited(_ sender: NSDraggingInfo?) { controller?.clearFileDrag() }
    override func draggingEnded(_ sender: NSDraggingInfo) { controller?.clearFileDrag() }

    func screenPoint(_ event: NSEvent) -> CGPoint {
        window?.convertPoint(toScreen: event.locationInWindow) ?? NSEvent.mouseLocation
    }
}

private final class HoverButton: NSButton {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

private final class HoverActions: NSView {
    static let height: CGFloat = 29
    let reset = HoverButton(title: "장식 리셋", target: nil, action: nil)
    let size = HoverButton(title: "크기", target: nil, action: nil)
    let quit = HoverButton(title: "종료", target: nil, action: nil)

    override init(frame: NSRect) {
        super.init(frame: frame)
        appearance = NSAppearance(named: .darkAqua)
        reset.image = NSImage(systemSymbolName: "arrow.counterclockwise", accessibilityDescription: nil)
        size.image = NSImage(systemSymbolName: "arrow.up.left.and.arrow.down.right", accessibilityDescription: nil)
        quit.image = NSImage(systemSymbolName: "power", accessibilityDescription: nil)
        for button in [reset, size, quit] {
            button.bezelStyle = .rounded
            button.imagePosition = .imageLeading
            button.font = .systemFont(ofSize: 11, weight: .semibold)
            button.bezelColor = color(0x314B44)
            addSubview(button)
        }
        quit.bezelColor = color(0x543843)
    }

    required init?(coder: NSCoder) { nil }

    override func layout() {
        super.layout()
        let scale = bounds.height / Self.height
        reset.frame = CGRect(x: bounds.midX - 124 * scale, y: 0, width: 99 * scale, height: bounds.height)
        size.frame = CGRect(x: bounds.midX - 18 * scale, y: 0, width: 68 * scale, height: bounds.height)
        quit.frame = CGRect(x: bounds.midX + 57 * scale, y: 0, width: 67 * scale, height: bounds.height)
    }

    func contains(_ point: CGPoint) -> Bool {
        reset.frame.contains(point) || size.frame.contains(point) || quit.frame.contains(point)
    }
}

private final class DetailBadge: NSView {
    private let font = NSFont.systemFont(ofSize: 12, weight: .semibold)
    var title: String? {
        didSet {
            if oldValue != title { needsDisplay = true }
            isHidden = title == nil
        }
    }

    var preferredWidth: CGFloat {
        let size = (title as NSString?)?.size(withAttributes: [.font: font]) ?? .zero
        return min(300, max(80, size.width.rounded(.up) + 22))
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let title else { return }
        let capsule = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 8, yRadius: 8)
        color(0x172825, alpha: 0.95).setFill()
        capsule.fill()
        color(0xB09F75, alpha: 0.78).setStroke()
        capsule.stroke()
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineBreakMode = .byTruncatingMiddle
        let text = NSAttributedString(string: title, attributes: [
            .font: font, .foregroundColor: color(0xFFEAD1), .paragraphStyle: paragraph
        ])
        let height = text.size().height
        text.draw(in: CGRect(x: 6, y: (bounds.height - height) / 2, width: bounds.width - 12, height: height))
    }
}

private final class DropMarker: NSView {
    var point: CGPoint? {
        didSet { needsDisplay = true }
    }
    var scale: CGFloat = 1

    override func draw(_ dirtyRect: NSRect) {
        guard let point else { return }
        let target = NSBezierPath(ovalIn: CGRect(x: point.x - 11 * scale, y: point.y - 11 * scale,
                                                width: 22 * scale, height: 22 * scale))
        color(0x163C30, alpha: 0.72).setFill()
        target.fill()
        color(0xFDE0A1).setStroke()
        target.lineWidth = 1.5 * scale
        target.stroke()
        sparkle(at: point, radius: 7 * scale, tint: color(0xFFF2D0))
    }
}

final class DesktopTree: NSObject {
    private let stage = TreeStage()
    private let window = DesktopWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
    private let surface = DesktopSurface()
    private let sceneView = SCNView(frame: .zero)
    private let tray = OrnamentTray()
    private let marker = DropMarker()
    private let actions = HoverActions(frame: .zero)
    private let detail = DetailBadge(frame: .zero)
    private var falling: [FallingOrnament] = []
    private var timer: Timer?
    private var lastFrame: TimeInterval = 0
    private var motionActive = false
    private var lastFlicker: TimeInterval = 0
    private var saveDue: TimeInterval?
    private var savedState: SavedTree?
    private var lastPointer: CGPoint?
    private var lastHoverCheck: TimeInterval = 0
    private var hideTrayAfter: TimeInterval = 0
    private var anchor: CGPoint = .zero
    private var measuredAnchor: CGPoint = .zero
    private var activeDrag: DesktopDrag?
    private var draggingFiles = false
    private var trayIsAbove = true
    private var pendingTraySide: Bool?
    private var screenScale: CGFloat = 1
    private(set) var sizePercent = TreeSizing.defaultPercent
    private(set) var appliedSizePercent = TreeSizing.defaultPercent
    var onSizeSettings: (() -> Void)?
    private var windowVelocity: SIMD2<Float> = .zero
    private var acceleration: SIMD2<Float> = .zero
    private var lean: SIMD2<Float> = .zero
    private var leanVelocity: SIMD2<Float> = .zero
    private var yaw: Float = 0
    private var targetYaw: Float = 0
    private var yawSpeed: Float = 0
    private var scrollingTree = false
    private var visible = false

    var isVisible: Bool { visible }

    private static let stateKey = "desktop-tree-layout-v1"

    override init() {
        super.init()
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.acceptsMouseMovedEvents = true
        window.isMovable = false
        window.animationBehavior = .none
        window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        window.contentView = surface
        surface.controller = self
        surface.registerForDraggedTypes([.fileURL])

        sceneView.scene = stage.scene
        sceneView.pointOfView = stage.viewpoint
        sceneView.backgroundColor = .clear
        sceneView.antialiasingMode = .multisampling4X
        sceneView.preferredFramesPerSecond = 60
        sceneView.rendersContinuously = false
        tray.wantsLayer = true
        marker.wantsLayer = true
        detail.wantsLayer = true
        surface.addSubview(sceneView)
        surface.addSubview(tray)
        surface.addSubview(marker)
        surface.addSubview(actions)
        surface.addSubview(detail)
        actions.reset.target = self
        actions.reset.action = #selector(resetDecorations)
        actions.size.target = self
        actions.size.action = #selector(showSizeSettings)
        actions.quit.target = self
        actions.quit.action = #selector(quitApp)
        setTrayVisible(false)
        marker.isHidden = true
        detail.isHidden = true

        if let data = UserDefaults.standard.data(forKey: Self.stateKey),
           let saved = try? JSONDecoder().decode(SavedTree.self, from: data),
           saved.x.isFinite, saved.y.isFinite, saved.yaw.isFinite {
            savedState = saved
            sizePercent = TreeSizing.validPercent(saved.sizePercent)
            anchor = CGPoint(x: saved.x, y: saved.y)
            yaw = saved.yaw
            targetYaw = saved.yaw
            stage.rotating.simdEulerAngles.y = yaw
            stage.load(saved.items, lightMode: saved.lightMode)
        } else {
            anchor = initialAnchor()
        }
        layout(at: anchor)
        measuredAnchor = anchor
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    func show() {
        guard !visible else { return }
        visible = true
        window.orderFrontRegardless()
        lastFrame = 0
        adjustTimer()
    }

    func hide() {
        finishDrag(at: nil)
        clearFileDrag()
        visible = false
        for ornament in falling { ornament.sprite.close() }
        falling.removeAll()
        timer?.invalidate()
        timer = nil
        setTrayVisible(false)
        detail.title = nil
        window.orderOut(nil)
        save()
    }

    func save() {
        saveDue = nil
        let state = SavedTree(x: anchor.x, y: anchor.y, yaw: normalized(targetYaw), items: stage.attachments,
                              lightMode: stage.lightMode, sizePercent: sizePercent)
        guard state != savedState, let data = try? JSONEncoder().encode(state) else { return }
        UserDefaults.standard.set(data, forKey: Self.stateKey)
        savedState = state
    }

    @discardableResult
    func resize(to percent: Double) -> Double {
        let requested = TreeSizing.validPercent(percent)
        guard requested != sizePercent else { return appliedSizePercent }
        sizePercent = requested
        layout(at: anchor)
        measuredAnchor = anchor
        saveDue = ProcessInfo.processInfo.systemUptime + 0.25
        return appliedSizePercent
    }

    func sizePanelOrigin(for size: CGSize) -> CGPoint {
        let display = display(at: anchor)
        let inset: CGFloat = 18
        let left = anchor.x >= display.midX
        let x = left ? display.minX + inset : display.maxX - size.width - inset
        return CGPoint(x: x, y: display.midY - size.height / 2)
    }

    func resetPosition() {
        finishDrag(at: nil)
        layout(at: initialAnchor())
        measuredAnchor = anchor
        save()
    }

    private func initialAnchor() -> CGPoint {
        let screen = NSScreen.main?.visibleFrame ?? NSScreen.screens.first?.visibleFrame
            ?? CGRect(x: 0, y: 0, width: 900, height: 650)
        return CGPoint(x: screen.maxX - 182, y: screen.minY + 22)
    }

    @objc private func screensChanged() {
        finishDrag(at: nil)
        clearFileDrag()
        layout(at: anchor)
        measuredAnchor = anchor
        save()
    }

    private func display(at point: CGPoint) -> CGRect {
        let screens = NSScreen.screens
        if let containing = screens.first(where: { $0.frame.contains(point) }) { return containing.visibleFrame }
        func distance(_ rect: CGRect) -> CGFloat {
            let dx = max(rect.minX - point.x, point.x - rect.maxX, 0)
            let dy = max(rect.minY - point.y, point.y - rect.maxY, 0)
            return dx * dx + dy * dy
        }
        return screens.min { distance($0.frame) < distance($1.frame) }?.visibleFrame
            ?? CGRect(x: 0, y: 0, width: 900, height: 650)
    }

    private func layout(at desired: CGPoint) {
        let geometry = TreeLayout(anchor: desired, display: display(at: desired), percent: sizePercent,
                                  hoverHeight: OrnamentTray.height + HoverActions.height)
        anchor = geometry.anchor
        screenScale = geometry.sceneScale
        appliedSizePercent = 100 * geometry.sceneScale / geometry.uiScale

        if case .ornament = activeDrag {
            pendingTraySide = geometry.trayAbove
        } else if geometry.trayAbove != trayIsAbove, !tray.isHidden, activeDrag == nil {
            pendingTraySide = geometry.trayAbove
        } else {
            trayIsAbove = geometry.trayAbove
            pendingTraySide = nil
        }
        let ribbon = geometry.ribbon(above: trayIsAbove, trayHeight: OrnamentTray.height, actionsHeight: HoverActions.height)
        let frame = geometry.scene.union(ribbon.tray).union(ribbon.actions)
        let sceneFrame = geometry.scene.offsetBy(dx: -frame.minX, dy: -frame.minY)
        let trayFrame = ribbon.tray.offsetBy(dx: -frame.minX, dy: -frame.minY)
        let actionsFrame = ribbon.actions.offsetBy(dx: -frame.minX, dy: -frame.minY)
        if sceneView.frame != sceneFrame { sceneView.frame = sceneFrame }
        if tray.frame != trayFrame { tray.frame = trayFrame }
        if actions.frame != actionsFrame { actions.frame = actionsFrame }
        tray.magnification = geometry.uiScale
        let markerFrame = CGRect(origin: .zero, size: frame.size)
        if marker.frame != markerFrame { marker.frame = markerFrame }
        marker.scale = geometry.uiScale

        if window.frame.size != frame.size {
            window.setFrame(frame, display: visible)
        } else if window.frame.origin != frame.origin {
            window.setFrameOrigin(frame.origin)
        }
    }

    private func local(_ point: CGPoint) -> CGPoint {
        surface.convert(window.convertPoint(fromScreen: point), from: nil)
    }

    private func hit(at point: CGPoint, layers: Int) -> SCNHitTestResult? {
        let inScene = sceneView.convert(point, from: surface)
        guard sceneView.bounds.contains(inScene) else { return nil }
        return sceneView.hitTest(inScene, options: [
            .categoryBitMask: layers,
            .searchMode: SCNHitTestSearchMode.closest.rawValue,
            .ignoreHiddenNodes: true,
            .backFaceCulling: false
        ]).first
    }

    private func id(for node: SCNNode) -> UUID? {
        var current: SCNNode? = node
        while let node = current {
            if let name = node.name, let uuid = UUID(uuidString: name) { return uuid }
            current = node.parent
        }
        return nil
    }

    private func trayPoint(_ local: CGPoint) -> CGPoint {
        tray.convert(local, from: surface)
    }

    private func aboveDesktop(at point: CGPoint) -> Bool {
        let top = NSWindow.windowNumber(at: point, belowWindowWithWindowNumber: 0)
        guard top > 0, top != window.windowNumber else { return false }
        let info = CGWindowListCopyWindowInfo(.optionIncludingWindow, CGWindowID(top)) as? [[String: Any]]
        let level = info?.first?[kCGWindowLayer as String] as? Int
        return level.map { $0 >= window.level.rawValue } ?? true
    }

    private func updateHover(now: TimeInterval, pointer: CGPoint) {
        guard !draggingFiles else { return }
        guard activeDrag == nil, visible, window.frame.contains(pointer) else {
            if activeDrag == nil, now > hideTrayAfter { setTrayVisible(false) }
            detail.title = nil
            return
        }
        guard pointer != lastPointer || now - lastHoverCheck > 0.12 else { return }
        lastPointer = pointer
        lastHoverCheck = now
        let point = local(pointer)
        let inTray = !tray.isHidden && tray.contains(trayPoint(point))
        let inActions = !actions.isHidden && actions.contains(actions.convert(point, from: surface))
        let target = inTray || inActions ? nil : hit(at: point, layers: HitLayer.visible)
        let inTree = target != nil
        let interactive = inTree || inTray || inActions
        let occluded = interactive && aboveDesktop(at: pointer)
        if interactive && !occluded {
            hideTrayAfter = now + 0.44
            setTrayVisible(true)
            tray.hovering = inTray ? tray.index(at: trayPoint(point)) : nil
        } else {
            tray.hovering = nil
            if now > hideTrayAfter || occluded { setTrayVisible(false) }
        }
        if !occluded, let node = target?.node {
            if node.categoryBitMask == HitLayer.lightControl, let mode = stage.lightMode {
                showDetail(mode == .off ? "전구 꺼짐" : mode.title, near: point)
                return
            }
            if let id = id(for: node), let artwork = stage.ornaments[id]?.shortcutArtwork {
                showDetail(artwork.name, near: point)
                return
            }
        }
        detail.title = nil
    }

    private func showDetail(_ title: String, near point: CGPoint) {
        detail.title = title
        let width = detail.preferredWidth
        let x = min(max(point.x - width / 2, 2), surface.bounds.width - width - 2)
        detail.frame = CGRect(x: x, y: point.y + 14, width: width, height: 23)
    }

    private func setTrayVisible(_ show: Bool) {
        guard tray.isHidden == show || actions.isHidden == show else { return }
        tray.isHidden = !show
        actions.isHidden = !show
        tray.hovering = nil
        if !show, pendingTraySide != nil { layout(at: anchor) }
    }

    @objc private func resetDecorations() {
        stage.resetDecorations()
        detail.title = nil
        save()
    }

    @objc private func quitApp() { NSApp.terminate(nil) }
    @objc private func showSizeSettings() { onSizeSettings?() }

    fileprivate func press(_ event: NSEvent) {
        let screenPoint = surface.screenPoint(event)
        let point = local(screenPoint)
        if !tray.isHidden {
            let position = trayPoint(point)
            if let index = tray.index(at: position) {
                beginOrnament(tray.items[index], original: nil)
                return
            }
            if tray.contains(position) { return }
        }
        guard let target = hit(at: point, layers: HitLayer.visible) else { return }
        if target.node.categoryBitMask == HitLayer.lightControl, let mode = stage.lightMode {
            let next = mode.next
            setLightMode(next)
            showDetail(next == .off ? "전구 꺼짐" : next.title, near: point)
            return
        }
        if let identifier = id(for: target.node), let item = stage.attachments.first(where: { $0.id == identifier }) {
            if event.clickCount == 2, let shortcut = item.shortcut {
                openShortcut(shortcut)
            } else {
                beginOrnament(item.kind, original: item)
            }
        } else {
            activeDrag = .tree(pointer: screenPoint, start: anchor)
            NSCursor.closedHand.push()
            setTrayVisible(false)
        }
    }

    private func beginOrnament(_ kind: Ornament, original: Attachment?) {
        activeDrag = .ornament(OrnamentDrag(kind: kind, original: original))
        tray.hovering = nil
        NSCursor.closedHand.push()
    }

    fileprivate func drag(_ event: NSEvent) {
        guard let activeDrag else { return }
        let pointer = surface.screenPoint(event)
        switch activeDrag {
        case let .tree(startPointer, start):
            let previousAnchor = anchor
            layout(at: CGPoint(x: start.x + pointer.x - startPointer.x, y: start.y + pointer.y - startPointer.y))
            if anchor != previousAnchor { wakeMotion() }
        case .ornament:
            updateOrnament(at: pointer)
        }
    }

    private func updateOrnament(at screenPoint: CGPoint) {
        guard case var .ornament(drag) = activeDrag else { return }
        let artwork = drag.original.flatMap { stage.ornaments[$0.id]?.shortcutArtwork?.face }
        if drag.sprite == nil, let image = artwork ?? tray.image(for: drag.kind) {
            drag.sprite = OrnamentSprite(image: image, scale: screenScale, level: window.level)
            if let original = drag.original { stage.setDecorationOpacity(0.25, for: original.id) }
        }
        drag.sprite?.follow(screenPoint)
        drag.destination = aboveDesktop(at: screenPoint) ? nil : dropLocation(at: local(screenPoint))
        activeDrag = .ornament(drag)
        showMarker(drag.destination)
    }

    private func dropLocation(at point: CGPoint) -> DropLocation? {
        guard let branch = hit(at: point, layers: HitLayer.branches) else { return nil }
        let world = branch.simdWorldCoordinates
        let target = sceneView.projectPoint(SCNVector3(world.x, world.y, world.z))
        return DropLocation(point: stage.rotating.simdConvertPosition(world, from: nil),
                            normal: stage.rotating.simdConvertVector(branch.simdWorldNormal, from: nil),
                            marker: surface.convert(CGPoint(x: CGFloat(target.x), y: CGFloat(target.y)),
                                                    from: sceneView))
    }

    private func showMarker(_ drop: DropLocation?) {
        marker.point = drop?.marker
        marker.isHidden = marker.point == nil
    }

    fileprivate func updateFileDrag(at point: CGPoint) -> Bool {
        guard activeDrag == nil, visible else { return false }
        if !draggingFiles {
            draggingFiles = true
            setTrayVisible(false)
            detail.title = nil
        }
        let drop = dropLocation(at: point)
        showMarker(drop)
        return drop != nil
    }

    fileprivate func clearFileDrag() {
        guard draggingFiles else { return }
        draggingFiles = false
        showMarker(nil)
    }

    fileprivate func addFileShortcuts(_ urls: [URL], at point: CGPoint) -> Bool {
        defer { clearFileDrag() }
        guard activeDrag == nil, visible, let first = dropLocation(at: point) else { return false }
        let shortcuts = urls.compactMap(FileShortcut.init(url:))
        guard !shortcuts.isEmpty else { return false }

        var drops = [first]
        if shortcuts.count > 1 {
            let spacing = 49 * screenScale
            var offsets: [(x: Int, y: Int, distance: Int)] = []
            for y in -8...8 {
                for x in -8...8 where x != 0 || y != 0 {
                    offsets.append((x, y, x * x + y * y))
                }
            }
            offsets.sort { $0.distance < $1.distance }
            for offset in offsets {
                let nearby = CGPoint(x: point.x + CGFloat(offset.x) * spacing, y: point.y + CGFloat(offset.y) * spacing)
                if let drop = dropLocation(at: nearby) { drops.append(drop) }
                if drops.count == shortcuts.count { break }
            }
        }

        for (index, shortcut) in shortcuts.enumerated() {
            let drop = drops[index % drops.count]
            stage.install(Attachment(kind: .shortcut, point: drop.point, normal: drop.normal,
                                     seed: UInt64.random(in: 1...UInt64.max), shortcut: shortcut))
        }
        save()
        return true
    }

    fileprivate func release(_ event: NSEvent) {
        finishDrag(at: surface.screenPoint(event))
    }

    private func finishDrag(at dropped: CGPoint?) {
        guard activeDrag != nil else { return }
        if case let .ornament(drag) = activeDrag, let dropped, drag.sprite != nil {
            updateOrnament(at: dropped)
        }
        if case let .ornament(drag) = activeDrag {
            if let original = drag.original { stage.setDecorationOpacity(1, for: original.id) }
            if let dropped, let sprite = drag.sprite {
                if let drop = drag.destination {
                    var item = drag.original ?? Attachment(kind: drag.kind, point: drop.point,
                                                            normal: drop.normal, seed: UInt64.random(in: 1...UInt64.max))
                    item.point = drop.point
                    item.normal = drop.normal
                    stage.install(item)
                    wakeMotion()
                    sprite.close()
                } else {
                    if let original = drag.original { stage.remove(original.id) }
                    falling.append(sprite.drop(at: ProcessInfo.processInfo.systemUptime,
                                               floor: display(at: dropped).minY))
                }
            } else {
                drag.sprite?.close()
            }
        }
        activeDrag = nil
        marker.point = nil
        marker.isHidden = true
        NSCursor.pop()
        hideTrayAfter = ProcessInfo.processInfo.systemUptime + 0.55
        save()
    }

    fileprivate func scroll(_ event: NSEvent) {
        guard activeDrag == nil else { return }
        let point = local(surface.screenPoint(event))
        if !tray.isHidden && tray.contains(trayPoint(point)) {
            let signal = abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY)
                ? event.scrollingDeltaX : event.scrollingDeltaY
            tray.scroll(by: signal * (event.hasPreciseScrollingDeltas ? 1 : 9))
            tray.hovering = tray.index(at: trayPoint(point))
            scrollingTree = false
            return
        }
        let overTree = hit(at: point, layers: HitLayer.visible) != nil
        guard overTree || (scrollingTree && !event.momentumPhase.isEmpty) else { return }
        scrollingTree = true
        let multiplier: CGFloat = event.hasPreciseScrollingDeltas ? 0.0135 : 0.19
        targetYaw += Float(max(-0.65, min(0.65, event.scrollingDeltaY * multiplier)))
        wakeMotion()
        saveDue = ProcessInfo.processInfo.systemUptime + 0.42
    }

    fileprivate func contextMenu(_ event: NSEvent) {
        let point = local(surface.screenPoint(event))
        guard let result = hit(at: point, layers: HitLayer.visible) else { return }
        let menu = NSMenu()
        if result.node.categoryBitMask == HitLayer.lightControl, let currentMode = stage.lightMode {
            for mode in LightMode.allCases {
                let choice = NSMenuItem(title: mode.title, action: #selector(selectLightMode(_:)), keyEquivalent: "")
                choice.target = self
                choice.representedObject = mode.rawValue
                choice.state = mode == currentMode ? .on : .off
                menu.addItem(choice)
            }
        } else if let identifier = id(for: result.node),
                  let item = stage.attachments.first(where: { $0.id == identifier }) {
            if item.shortcut != nil {
                let open = NSMenuItem(title: "바로가기 열기", action: #selector(openShortcutFromMenu(_:)), keyEquivalent: "")
                open.target = self
                open.representedObject = identifier.uuidString
                menu.addItem(open)
                menu.addItem(.separator())
            }
            let remove = NSMenuItem(title: "\(item.kind.title) 제거", action: #selector(removeOrnament(_:)), keyEquivalent: "")
            remove.target = self
            remove.representedObject = identifier.uuidString
            menu.addItem(remove)
        }
        if !menu.items.isEmpty { NSMenu.popUpContextMenu(menu, with: event, for: surface) }
    }

    @objc private func removeOrnament(_ sender: NSMenuItem) {
        guard let text = sender.representedObject as? String, let uuid = UUID(uuidString: text) else { return }
        stage.remove(uuid)
        save()
    }

    @objc private func openShortcutFromMenu(_ sender: NSMenuItem) {
        guard let text = sender.representedObject as? String, let uuid = UUID(uuidString: text),
              let shortcut = stage.attachments.first(where: { $0.id == uuid })?.shortcut else { return }
        openShortcut(shortcut)
    }

    private func openShortcut(_ shortcut: FileShortcut) {
        if let url = shortcut.destination(), NSWorkspace.shared.open(url) { return }
        detail.title = nil
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "바로가기를 열 수 없어요"
        alert.informativeText = "‘\(shortcut.savedName)’의 원본이 열리지 않습니다. 원본이 있는지 확인해 주세요."
        alert.addButton(withTitle: "확인")
        alert.runModal()
    }

    @objc private func selectLightMode(_ sender: NSMenuItem) {
        guard let text = sender.representedObject as? String, let mode = LightMode(rawValue: text) else { return }
        setLightMode(mode)
    }

    private func setLightMode(_ mode: LightMode) {
        stage.setLightMode(mode, at: lightTime(ProcessInfo.processInfo.systemUptime))
        save()
    }

    private func lightTime(_ now: TimeInterval) -> Float {
        Float(now.truncatingRemainder(dividingBy: 12_000))
    }

    private func normalized(_ angle: Float) -> Float {
        angle.truncatingRemainder(dividingBy: turn)
    }

    private func wakeMotion() {
        if !motionActive {
            motionActive = true
            lastFrame = ProcessInfo.processInfo.systemUptime
            adjustTimer()
        }
    }

    private func adjustTimer() {
        guard visible else { return }
        let animating = motionActive || activeDrag != nil || !tray.isHidden || !falling.isEmpty || stage.hasAmbientAnimation
        let interval: TimeInterval = animating ? 1.0 / 60 : 1.0 / 20
        guard timer?.timeInterval != interval else { return }
        timer?.invalidate()
        let next = Timer(timeInterval: interval, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
        next.tolerance = animating ? 0 : 0.007
        timer = next
        RunLoop.main.add(next, forMode: .common)
    }

    private func advanceMotion(delta: Float) {
        let displacement = SIMD2(Float(anchor.x - measuredAnchor.x), Float(anchor.y - measuredAnchor.y))
        measuredAnchor = anchor
        let oldVelocity = windowVelocity
        windowVelocity += (displacement / delta - windowVelocity) * (1 - exp(-delta * 20))
        let rawAcceleration = (windowVelocity - oldVelocity) / (delta * 8700)
        acceleration += (simd_clamp(rawAcceleration, SIMD2(repeating: -1.4), SIMD2(repeating: 1.4)) - acceleration)
            * (1 - exp(-delta * 15))
        let targetLean = SIMD2(acceleration.y * -0.12, acceleration.x * 0.20)
            + SIMD2(windowVelocity.y * -0.00004, windowVelocity.x * 0.000075)
        let previousYawSpeed = yawSpeed
        let step = min(0.31, max(-0.31, (targetYaw - yaw) * (1 - exp(-delta * 13.5))))
        if abs(targetYaw - yaw) > 0.0001 {
            yaw += step
            stage.rotating.simdEulerAngles.y = yaw
        } else if abs(yaw) > turn {
            yaw = normalized(targetYaw)
            targetYaw = yaw
            stage.rotating.simdEulerAngles.y = yaw
        }
        yawSpeed += (step / delta - yawSpeed) * (1 - exp(-delta * 16))
        let rotationalAcceleration = min(3.2, max(-3.2, (yawSpeed - previousYawSpeed) / (delta * 15)))

        let substeps = max(1, Int(ceil(delta * 120)))
        let timestep = delta / Float(substeps)
        let pushing = stage.rotating.simdOrientation.inverse.act(V3(acceleration.x, 0, acceleration.y * 0.61))
        for _ in 0..<substeps {
            leanVelocity += ((targetLean - lean) * 58 - leanVelocity * 8.2) * timestep
            lean += leanVelocity * timestep
            let localTilt = stage.rotating.simdOrientation.inverse.act(V3(lean.x, 0, lean.y))
            for ornament in stage.ornaments.values {
                let point = ornament.attachment.point
                let radius = V3(point.x, 0, point.z)
                let tangent = V3(radius.z, 0, -radius.x)
                let force = pushing + tangent * (rotationalAcceleration * 0.24) - radius * (yawSpeed * yawSpeed * 0.009)
                ornament.step(delta: timestep, acceleration: force, tilt: SIMD2(localTilt.x, localTilt.z))
            }
        }
        if abs(stage.body.simdEulerAngles.x - lean.x) > 0.00012 { stage.body.simdEulerAngles.x = lean.x }
        if abs(stage.body.simdEulerAngles.z - lean.y) > 0.00012 { stage.body.simdEulerAngles.z = lean.y }

        if abs(targetYaw - yaw) <= 0.0001, abs(yawSpeed) < 0.002,
           simd_length_squared(windowVelocity) < 0.0025, simd_length_squared(acceleration) < 0.0000001,
           simd_length_squared(lean) < 0.0000002, simd_length_squared(leanVelocity) < 0.000008,
           stage.ornaments.values.allSatisfy(\.isSettled) {
            motionActive = false
            yaw = normalized(targetYaw)
            targetYaw = yaw
            yawSpeed = 0
            windowVelocity = .zero
            acceleration = .zero
            lean = .zero
            leanVelocity = .zero
            stage.rotating.simdEulerAngles.y = yaw
            stage.body.simdEulerAngles = .zero
            for ornament in stage.ornaments.values { ornament.settle() }
        }
    }

    @objc private func tick() {
        let now = ProcessInfo.processInfo.systemUptime
        let delta = Float(lastFrame == 0 ? 1.0 / 60 : min(0.045, now - lastFrame))
        lastFrame = now
        guard delta > 0 else { return }

        let wasMoving = motionActive
        if wasMoving { advanceMotion(delta: delta) }
        if (wasMoving && !motionActive) || ((wasMoving || stage.hasAmbientAnimation) && now - lastFlicker >= 1.0 / 32) {
            stage.updateLights(at: lightTime(now))
            lastFlicker = now
        }
        let pointer = NSEvent.mouseLocation
        updateHover(now: now, pointer: pointer)
        if !tray.isHidden, activeDrag == nil, !draggingFiles {
            let overTray = tray.contains(trayPoint(local(pointer)))
            if overTray {
                tray.hovering = tray.index(at: trayPoint(local(pointer)))
            } else {
                tray.animate(delta: CGFloat(delta))
            }
        }
        falling.removeAll { !$0.advance(to: now) }
        if let saveDue, now >= saveDue { save() }
        adjustTimer()
    }
}
