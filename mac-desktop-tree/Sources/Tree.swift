import AppKit
import SceneKit
import simd

enum HitLayer {
    static let branches = 1
    static let base = 2
    static let ornament = 4
    static let wire = 8
    static let decoration = 16
    static let glow = 32
    static let lightControl = 64
    static let tinsel = 128
    static let visible = branches | base | ornament | wire | decoration | lightControl | tinsel
}

func setLayer(_ node: SCNNode, _ layer: Int) {
    node.categoryBitMask = layer
    node.enumerateChildNodes { child, _ in child.categoryBitMask = layer }
}

struct Attachment: Codable, Equatable {
    var id = UUID()
    let kind: Ornament
    var point: V3
    var normal: V3
    let seed: UInt64
    // Older saves stored the light mode on each strand.
    var lightMode: LightMode?
    var shortcut: FileShortcut?
}

private struct Bough {
    let bottom: Float
    let tip: Float
    let width: Float
    let branches: Int
    let phase: Float

    func radius(at fraction: Float, angle: Float) -> Float {
        let shape: Float
        if fraction < 0.19 {
            shape = mix(0.30, 1, fraction / 0.19)
        } else {
            shape = pow(max(0.001, (1 - fraction) / 0.81), 0.73)
        }
        let lobe = cos(Float(branches) * angle + phase + fraction * 1.4)
        let outline = 0.89 + 0.105 * lobe + 0.026 * sin(angle * 17 + phase + fraction * 5)
        return max(0.009, width * shape * outline)
    }
}

private let boughs = [
    Bough(bottom: 0.78, tip: 2.02, width: 1.45, branches: 10, phase: 0.7),
    Bough(bottom: 1.23, tip: 2.49, width: 1.28, branches: 9, phase: 3.1),
    Bough(bottom: 1.74, tip: 2.91, width: 1.10, branches: 9, phase: 1.3),
    Bough(bottom: 2.20, tip: 3.28, width: 0.88, branches: 8, phase: 4.2),
    Bough(bottom: 2.63, tip: 3.64, width: 0.67, branches: 7, phase: 1.2),
    Bough(bottom: 3.00, tip: 3.89, width: 0.49, branches: 7, phase: 2.5),
    Bough(bottom: 3.32, tip: 4.09, width: 0.33, branches: 6, phase: 4.7)
]

private func pineRadius(at y: Float, angle: Float) -> Float {
    var radius: Float = 0.06
    for bough in boughs where y >= bough.bottom && y < bough.tip {
        radius = max(radius, bough.radius(at: (y - bough.bottom) / (bough.tip - bough.bottom), angle: angle))
    }
    return radius
}

func wrapPath(for attachment: Attachment, segments: Int) -> [V3] {
    var random = RandomStream(state: attachment.seed)
    _ = random.value() // Keep the first sample reserved for the original light pattern.
    let start = random.range(0, turn) + atan2(attachment.point.x, attachment.point.z)
    let direction: Float = random.value() < 0.5 ? -1 : 1
    let turns = random.range(2.12, 2.87)
    let rise = random.range(0.59, 0.88) * (attachment.point.y > 2.65 ? -1 : 1)
    let offset = random.range(0, turn)
    return (0...segments).map { step in
        let t = Float(step) / Float(segments)
        let angle = start + direction * turns * turn * t
        let middle = mix(1.26, 3.38, t) + (attachment.point.y - 2.05) * 0.25
        let y = min(3.88, max(0.99, middle + rise * (t - 0.5) + sin(angle + offset) * 0.16))
        let envelope = max(pineRadius(at: y, angle: angle),
                           pineRadius(at: y - 0.09, angle: angle) * 0.96,
                           pineRadius(at: y + 0.09, angle: angle) * 0.97)
        let radius = envelope + 0.074 + sin(t * turn * 7 + offset) * 0.020
        return V3(sin(angle) * radius, y, cos(angle) * radius)
    }
}

private func makeBoughs() -> SCNNode {
    let node = SCNNode()
    let surfaces = [
        Paint.material(0x103C2D, rough: 0.93),
        Paint.material(0x185640, rough: 0.90),
        Paint.material(0x1D674A, rough: 0.87),
        Paint.material(0x2B7755, rough: 0.86),
        Paint.material(0x418663, rough: 0.82),
        Paint.material(0x5B9870, rough: 0.81)
    ]
    var mesh = Array(repeating: Mesh(), count: surfaces.count)
    var random = RandomStream(state: 1579)
    for bough in boughs {
        let slices = bough.branches * 8
        let heights: [Float] = [0, 0.10, 0.19, 0.32, 0.47, 0.63, 0.80, 0.94, 1]
        func point(_ fraction: Float, _ angle: Float) -> V3 {
            let radius = bough.radius(at: fraction, angle: angle)
            let droop = sin(angle * Float(bough.branches) + bough.phase) * bough.width * 0.045 * (1 - fraction)
            return V3(sin(angle) * radius, mix(bough.bottom, bough.tip, fraction) + droop, cos(angle) * radius)
        }
        for (lower, upper) in zip(heights, heights.dropFirst()) {
            for slice in 0..<slices {
                let angle = Float(slice) * turn / Float(slices)
                let next = Float(slice + 1) * turn / Float(slices)
                let a = point(lower, angle)
                let b = point(lower, next)
                let c = point(upper, next)
                let d = point(upper, angle)
                let outward = V3(sin(angle), 0, cos(angle))
                let baseTone = lower < 0.19 ? 0 : (lower < 0.33 ? 1 : 2)
                mesh[baseTone + Int(random.range(0, 2.55))].triangle(a, b, c, outward: outward)
                mesh[baseTone + Int(random.range(0, 2.55))].triangle(a, c, d, outward: outward)
            }
        }

        for _ in 0..<Int(390 * bough.width + 105) {
            let fraction = random.range(0.135, 0.91)
            let angle = random.range(0, turn)
            let origin = point(fraction, angle)
            let outward = V3(sin(angle), 0, cos(angle))
            let tangent = V3(cos(angle), 0, -sin(angle))
            let length = random.range(0.055, 0.185) * min(1, bough.width + 0.24)
            let spread = tangent * random.range(-0.28, 0.28)
            let tip = origin + (outward + spread + V3(0, random.range(-0.72, 0.44), 0)) * length
            let width = random.range(0.009, 0.023)
            let ridge = (origin + tip) * 0.5 + outward * width
            let index = 1 + Int(random.range(0, 4.92))
            mesh[index].triangle(origin - tangent * width, ridge, tip, outward: outward)
            mesh[max(1, index - 1)].triangle(origin + tangent * width, tip, ridge, outward: outward)
        }
    }
    for (surface, batch) in zip(surfaces, mesh) {
        surface.isDoubleSided = true
        part(node, batch.geometry(), surface)
    }
    setLayer(node, HitLayer.branches)
    return node
}

private func makeBase() -> SCNNode {
    let node = SCNNode()
    part(node, SCNCylinder(radius: 0.105, height: 1.14), Paint.cocoa, V3(0, 0.79, 0))
    let redClay = Paint.material(0x842D4E, metal: 0.20, rough: 0.38)
    let rim = Paint.material(0xA64562, metal: 0.24, rough: 0.38)
    part(node, spun([(0.001, 0.022), (0.325, 0.022), (0.372, 0.048), (0.435, 0.373),
                     (0.432, 0.433), (0.398, 0.447), (0.365, 0.402), (0.001, 0.332)]), redClay)
    part(node, spun([(0.42, 0.357), (0.454, 0.361), (0.464, 0.389), (0.463, 0.442),
                     (0.441, 0.462), (0.400, 0.461), (0.384, 0.435)]), rim)
    part(node, SCNCylinder(radius: 0.383, height: 0.016), Paint.material(0x37262A, rough: 0.91), V3(0, 0.413, 0))
    ring(node, 0.382, 0.012, Paint.gold, V3(0, 0.110, 0))
    ring(node, 0.458, 0.011, Paint.gold, V3(0, 0.414, 0))
    for index in 0..<24 {
        let angle = Float(index) * turn / 24
        let direction = V3(sin(angle), 0, cos(angle))
        rod(node, from: direction * 0.380 + V3(0, 0.11, 0),
            to: direction * 0.427 + V3(0, 0.351, 0), radius: 0.007, rim)
    }
    setLayer(node, HitLayer.base)
    return node
}

private func makeTopper() -> SCNNode {
    let node = SCNNode()
    node.simdPosition.y = 4.19
    star(node, radius: 0.245, Paint.gold, thickness: 0.023)
    setLayer(node, HitLayer.decoration)
    return node
}

final class HangingOrnament {
    let anchor = SCNNode()
    let pivot = SCNNode()
    let shortcutArtwork: ShortcutArtwork?
    var angle = SIMD2<Float>.zero
    var velocity = SIMD2<Float>.zero
    var attachment: Attachment

    init(_ attachment: Attachment) {
        self.attachment = attachment
        let artwork = attachment.shortcut?.artwork()
        self.shortcutArtwork = artwork
        let model = artwork?.model() ?? attachment.kind.model()
        let scale = attachment.kind.attachmentScale
        model.simdScale = V3(repeating: scale)
        pivot.addChildNode(model)
        let bounds = model.boundingBox
        let top = Float(bounds.max.y) * scale
        model.simdPosition.y = -top - 0.043
        ring(pivot, 0.026, 0.007, Paint.gold, V3(0, -0.029, 0), upright: true)
        anchor.addChildNode(pivot)
        anchor.name = attachment.id.uuidString
        setLayer(anchor, HitLayer.ornament)
        place()
    }

    func place() {
        let normal = attachment.normal
        let lateral = V3(attachment.point.x, 0, attachment.point.z)
        let radial = simd_length_squared(lateral) < 0.0001 ? V3(0, 0, 1) : simd_normalize(lateral)
        let clearance: Float = shortcutArtwork == nil ? 0.155 : 0.225
        anchor.simdPosition = attachment.point + radial * clearance + normal * 0.035 + V3(0, 0.050, 0)
        anchor.simdEulerAngles.y = atan2(radial.x, radial.z)
    }

    var isSettled: Bool {
        simd_length_squared(angle) < 0.00000016 && simd_length_squared(velocity) < 0.000016
    }

    func settle() {
        angle = .zero
        velocity = .zero
        pivot.simdEulerAngles = .zero
    }

    func step(delta: Float, acceleration: V3, tilt: SIMD2<Float>) {
        let local = anchor.simdOrientation.inverse.act(acceleration)
        let localTilt = anchor.simdOrientation.inverse.act(V3(tilt.x, 0, tilt.y))
        let target = SIMD2<Float>(min(0.75, max(-0.75, local.z * -0.46 - localTilt.x)),
                                  min(0.75, max(-0.75, local.x * 0.46 - localTilt.z)))
        velocity += ((target - angle) * 54 - velocity * 7.8) * delta
        angle += velocity * delta
        let current = pivot.simdEulerAngles
        if abs(current.x - angle.x) + abs(current.z - angle.y) > 0.00015 {
            pivot.simdEulerAngles = V3(angle.x, 0, angle.y)
        }
    }
}

final class TreeStage {
    let scene = SCNScene()
    let body = SCNNode()
    let rotating = SCNNode()
    let viewpoint: SCNNode
    private(set) var ornaments: [UUID: HangingOrnament] = [:]
    private(set) var wires: [UUID: LightString] = [:]
    private(set) var lightMode: LightMode?
    private var lightController: LightController?
    private var tinsel: [UUID: SCNNode] = [:]
    private let foilLight = SCNNode()
    private(set) var attachments: [Attachment] = []

    var hasAmbientAnimation: Bool { lightMode?.isAnimated == true || !tinsel.isEmpty }

    init() {
        scene.background.contents = NSColor.clear
        scene.rootNode.addChildNode(body)
        body.addChildNode(rotating)
        rotating.addChildNode(makeBase())
        rotating.addChildNode(makeBoughs())
        rotating.addChildNode(makeTopper())
        addStudioLights(to: scene)
        let light = SCNLight()
        light.type = .directional
        light.intensity = 480
        light.color = color(0xFFF1DF)
        light.categoryBitMask = HitLayer.tinsel
        foilLight.light = light
        foilLight.simdPosition = V3(-3, 4.5, 6)
        foilLight.look(at: SCNVector3(0, 2, 0))
        scene.rootNode.addChildNode(foilLight)
        viewpoint = camera(in: scene, distance: 9.92, target: V3(0, 2.07, 0), rise: 0.83, fieldOfView: 29)
    }

    func load(_ items: [Attachment], lightMode savedMode: LightMode? = nil) {
        if items.contains(where: { $0.kind.isLightString }) {
            lightMode = savedMode ?? items.first { $0.kind.isLightString && $0.lightMode != nil }?.lightMode
        }
        for item in items { install(item) }
    }

    func install(_ item: Attachment) {
        guard item.kind != .moon, item.kind != .shortcut || item.shortcut != nil else { return }
        if let index = attachments.firstIndex(where: { $0.id == item.id }) {
            attachments[index] = item
        } else {
            attachments.append(item)
        }
        if item.kind.isLightString {
            let mode = lightMode ?? .initial(for: item)
            lightMode = mode
            wires.removeValue(forKey: item.id)?.remove()
            let wire = LightString(item)
            wire.flicker(in: mode, at: 0.6)
            wires[item.id] = wire
            rotating.addChildNode(wire.node)
            scene.rootNode.addChildNode(wire.lead)
            layoutLeads()
        } else if let tint = item.kind.tinselTint {
            tinsel.removeValue(forKey: item.id)?.removeFromParentNode()
            let garland = SCNNode()
            garland.name = item.id.uuidString
            addTinsel(to: garland, path: wrapPath(for: item, segments: 220), tint: tint, seed: item.seed)
            setLayer(garland, HitLayer.tinsel)
            tinsel[item.id] = garland
            rotating.addChildNode(garland)
        } else if let ornament = ornaments[item.id] {
            ornament.attachment = item
            ornament.place()
            ornament.velocity.y += 1.15
        } else {
            let ornament = HangingOrnament(item)
            ornaments[item.id] = ornament
            rotating.addChildNode(ornament.anchor)
        }
    }

    func remove(_ id: UUID) {
        attachments.removeAll { $0.id == id }
        ornaments.removeValue(forKey: id)?.anchor.removeFromParentNode()
        tinsel.removeValue(forKey: id)?.removeFromParentNode()
        if let wire = wires.removeValue(forKey: id) {
            wire.remove()
            layoutLeads()
        }
    }

    func setDecorationOpacity(_ opacity: CGFloat, for id: UUID) {
        ornaments[id]?.anchor.opacity = opacity
        tinsel[id]?.opacity = opacity
        wires[id]?.node.opacity = opacity
        wires[id]?.lead.opacity = opacity
    }

    private func layoutLeads() {
        let ids = attachments.filter { $0.kind.isLightString }.map(\.id)
        guard !ids.isEmpty else {
            lightController?.node.removeFromParentNode()
            lightController = nil
            lightMode = nil
            return
        }
        let control = lightController ?? LightController()
        if lightController == nil {
            lightController = control
            scene.rootNode.addChildNode(control.node)
        }
        control.indicate(lightMode ?? .off)
        for (index, id) in ids.enumerated() {
            let lane: Float = ids.count > 1 ? 2 * Float(index) / Float(ids.count - 1) - 1 : 0
            wires[id]?.connect(to: control.inlet, lane: lane, rotating: rotating)
        }
    }

    func setLightMode(_ mode: LightMode, at time: Float) {
        guard let lightController else { return }
        lightMode = mode
        lightController.indicate(mode)
        for wire in wires.values { wire.flicker(in: mode, at: time) }
    }

    func updateLights(at time: Float) {
        if let lightMode {
            for wire in wires.values {
                wire.updateLead(rotating: rotating)
                wire.flicker(in: lightMode, at: time)
            }
        }
        if !tinsel.isEmpty {
            foilLight.simdPosition.x = -3 + 0.55 * sin(time * 0.43)
            foilLight.look(at: SCNVector3(0, 2, 0))
        }
    }

    func resetDecorations() {
        for ornament in ornaments.values { ornament.anchor.removeFromParentNode() }
        for wire in wires.values { wire.remove() }
        for garland in tinsel.values { garland.removeFromParentNode() }
        ornaments.removeAll()
        wires.removeAll()
        tinsel.removeAll()
        attachments.removeAll()
        layoutLeads()
    }
}
