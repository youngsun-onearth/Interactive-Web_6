import AppKit
import SceneKit
import simd

enum LightMode: String, CaseIterable, Codable {
    case twinkle, chase, alternating, dimming, steady, off

    var title: String {
        switch self {
        case .twinkle: return "반짝임"
        case .chase: return "흐르는 빛"
        case .alternating: return "교차 점멸"
        case .dimming: return "은은한 디밍"
        case .steady: return "잔잔하게 켜기"
        case .off: return "끄기"
        }
    }

    var isAnimated: Bool { self != .steady && self != .off }

    var next: LightMode {
        let next = (Self.allCases.firstIndex(of: self)! + 1) % Self.allCases.count
        return Self.allCases[next]
    }

    static func initial(for attachment: Attachment) -> LightMode {
        if let mode = attachment.lightMode { return mode }
        if attachment.kind == .lightsWarm { return .twinkle }
        var random = RandomStream(state: attachment.seed)
        let modes: [LightMode] = [.twinkle, .chase, .alternating]
        return modes[Int(random.range(0, Float(modes.count)))]
    }

    func brightness(time: Float, index: Int, phase: Float, frequency: Float) -> Float {
        switch self {
        case .twinkle:
            let wave = max(0, sin(time * frequency * 2.2 + phase))
            return 0.10 + pow(wave, 6) * 0.90
        case .chase:
            return 0.09 + pow(max(0, cos(time * 3.0 - Float(index) * 0.30)), 2.5) * 0.91
        case .alternating:
            return 0.05 + pow(0.5 + 0.5 * sin(time * 2.35 + Float(index % 2) * .pi), 3.6) * 0.95
        case .dimming:
            return 0.10 + (0.5 - 0.5 * cos(time * 1.30)) * 0.48
        case .steady:
            return 0.43
        case .off:
            return 0
        }
    }
}

private let cableMaterial = Paint.material(0x35564A, rough: 0.73)

final class LightController {
    let node = SCNNode()
    private let indicator = Paint.material(0xE5A85B, rough: 0.32)

    var inlet: V3 {
        node.simdPosition + node.simdOrientation.act(V3(0, 0.035, -0.187))
    }

    init() {
        node.simdPosition = V3(0.86, 0, 0.67)
        node.simdEulerAngles.y = -0.25
        let casing = Paint.material(0x303D3D, metal: 0.12, rough: 0.43)
        let rubber = Paint.material(0x637569, rough: 0.61)
        let trim = Paint.material(0xA6A995, metal: 0.5, rough: 0.33)
        box(node, V3(0.297, 0.117, 0.357), casing, V3(0, 0.059, 0), bevel: 0.038)
        let face = box(node, V3(0.184, 0.045, 0.199), rubber, V3(0, 0.112, 0.033), bevel: 0.022)
        face.simdEulerAngles.x = 0.26
        let rim = ring(node, 0.046, 0.006, trim, V3(0, 0.133, 0.039))
        rim.simdEulerAngles.x = 0.26
        indicator.emission.contents = color(0xFFE2A5)
        ball(node, 0.019, indicator, V3(0, 0.117, -0.095), scale: V3(1, 0.55, 1))
        setLayer(node, HitLayer.lightControl)

        let exit = V3(0, 0.029, 0.172)
        let bend = V3(0.18, 0.023, 0.277)
        let end = V3(0.37, 0.021, 0.371)
        let loop = cubicCurve(exit, exit + V3(0, 0, 0.24), bend + V3(-0.06, 0, 0.09), bend, steps: 18)
        let tail = cubicCurve(bend, bend + V3(0.22, 0, -0.12),
                              end + V3(0.08, 0, -0.025), end, steps: 18)
        let slack = part(node, tube(along: loop + tail.dropFirst(), radius: 0.017), cableMaterial)
        slack.categoryBitMask = HitLayer.glow
    }

    func indicate(_ mode: LightMode) {
        indicator.emission.intensity = mode == .off ? 0 : 0.56
    }
}

final class LightString {
    private struct Bulb {
        let surface: SCNMaterial
        let core: SCNMaterial
        let lens: NSColor
        let glow: SCNMaterial
        let phase: Float
        let frequency: Float
    }

    private static let colors: [UInt32] = [0xFFC155, 0xFF4A6B, 0x62FFA5, 0x68CBFF, 0xE18FFF, 0xFFD284]
    private static let glows = colors.map { hex -> NSImage in
        NSImage(size: CGSize(width: 96, height: 96), flipped: false) { rect in
            let stops = [color(0xFFF7E5, alpha: 0.96), color(hex, alpha: 0.76),
                         color(hex, alpha: 0.26), color(hex, alpha: 0)]
            guard let context = NSGraphicsContext.current?.cgContext,
                  let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                            colors: stops.map(\.cgColor) as CFArray,
                                            locations: [0, 0.16, 0.37, 1]) else { return false }
            let center = CGPoint(x: rect.midX, y: rect.midY)
            context.drawRadialGradient(gradient, startCenter: center, startRadius: 0,
                                       endCenter: center, endRadius: rect.width * 0.5, options: [])
            return true
        }
    }

    let node = SCNNode()
    let lead = SCNNode()
    private let isWarm: Bool
    private let socket: V3
    private var bulbs: [Bulb] = []
    private var lastSocket: V3?
    private let floorCable = SCNNode()
    private var lane: Float = 0
    private var renderedMode: LightMode?
    private var floorJoin: V3 = .zero

    init(_ attachment: Attachment) {
        var random = RandomStream(state: attachment.seed ^ 0x1392886443)
        isWarm = attachment.kind == .lightsWarm
        let count = 160
        let points = wrapPath(for: attachment, segments: count)
        socket = points[0]
        let sockets = Paint.material(0x25523C, rough: 0.79)
        part(node, tube(along: points, radius: 0.012), cableMaterial)

        for index in stride(from: 0, through: count, by: 4) {
            let point = points[index]
            let radial = simd_normalize(V3(point.x, 0, point.z))
            let position = point + radial * 0.034 - V3(0, 0.021, 0)
            let slot = isWarm ? Self.colors.count - 1 : Int(random.range(0, Float(Self.colors.count - 1)))
            let tint = color(Self.colors[slot])
            let dimTint = tint.blended(withFraction: 0.55, of: color(0x151E24)) ?? tint
            let surface = Paint.material(Self.colors[slot], rough: 0.20)
            surface.diffuse.contents = dimTint
            surface.emission.contents = tint

            let core = SCNMaterial()
            core.lightingModel = .constant
            core.diffuse.contents = dimTint

            let glow = SCNMaterial()
            glow.lightingModel = .constant
            glow.diffuse.contents = Self.glows[slot]
            glow.blendMode = .alpha
            glow.isDoubleSided = true
            glow.writesToDepthBuffer = false
            let halo = part(node, SCNPlane(width: 0.34, height: 0.34), glow, position)
            halo.constraints = [SCNBillboardConstraint()]
            halo.renderingOrder = 20
            rod(node, from: point, to: position, radius: 0.019, sockets)
            ball(node, 0.035, surface, position, scale: V3(0.85, 1.12, 0.85), segments: 14)
            ball(node, 0.015, core, position + radial * 0.027 - V3(0, 0.007, 0), segments: 10)
            bulbs.append(Bulb(surface: surface, core: core, lens: tint, glow: glow,
                              phase: random.range(0, turn), frequency: random.range(0.72, 1.9)))
        }
        node.name = attachment.id.uuidString
        lead.name = attachment.id.uuidString
        setLayer(node, HitLayer.wire)
        for child in node.childNodes where child.renderingOrder == 20 { child.categoryBitMask = HitLayer.glow }

        lead.addChildNode(floorCable)
        setLayer(lead, HitLayer.wire)
    }

    func remove() {
        node.removeFromParentNode()
        lead.removeFromParentNode()
    }

    func connect(to inlet: V3, lane: Float, rotating: SCNNode) {
        self.lane = lane
        let port = inlet + V3(lane * 0.073, 0, 0)
        let angle = 1.11 + lane * 0.28
        let coast = 0.63 + (lane + 1) * 0.09
        floorJoin = V3(sin(angle) * coast, 0.028, cos(angle) * coast)
        let loose = cubicCurve(floorJoin, V3(port.x + 0.33 + lane * 0.19, 0.028, 0.29),
                               V3(port.x + lane * 0.10, 0.028, 0.38), port, steps: 21)
        floorCable.geometry = tube(along: loose, radius: 0.013)
        floorCable.geometry?.firstMaterial = cableMaterial
        lastSocket = nil
        updateLead(rotating: rotating)
    }

    func updateLead(rotating: SCNNode) {
        let upper = rotating.simdConvertPosition(socket, to: nil)
        if let previous = lastSocket, simd_length_squared(previous - upper) < 0.00002 { return }
        lastSocket = upper

        let from = atan2(upper.x, upper.z)
        let to = 1.11 + lane * 0.28
        let sweep = atan2(sin(to - from), cos(to - from))
        let radial = V3(sin(from), 0, cos(from))
        let floorY: Float = 0.028
        func onFloor(radius: Float, angle: Float, y: Float = 0.028) -> V3 {
            V3(sin(angle) * radius, y, cos(angle) * radius)
        }
        let coast = 0.63 + (lane + 1) * 0.09
        let landing = onFloor(radius: coast, angle: from)
        let descent = cubicCurve(upper, upper + V3(0, -upper.y * 0.64, 0) + radial * 0.17,
                                 landing + radial * 0.18 + V3(0, 0.10, 0), landing, steps: 19)
        let arc = (1..<17).map { index -> V3 in
            let t = Float(index) / 17
            return onFloor(radius: coast + 0.060 * sin(t * .pi),
                           angle: from + sweep * t, y: floorY + 0.006 * sin(t * turn))
        }
        lead.geometry = tube(along: descent + arc + [floorJoin], radius: 0.013)
        lead.geometry?.firstMaterial = cableMaterial
    }

    func flicker(in mode: LightMode, at time: Float) {
        guard mode.isAnimated || renderedMode != mode else { return }
        renderedMode = mode
        for (index, bulb) in bulbs.enumerated() {
            let signal = mode.brightness(time: time, index: index, phase: bulb.phase, frequency: bulb.frequency)
            let brightness = CGFloat(signal) * (isWarm ? 0.62 : 1)
            bulb.surface.emission.intensity = brightness * 2.44
            bulb.core.diffuse.contents = bulb.lens.blended(withFraction: brightness * 0.91, of: .white)
            bulb.core.transparency = min(1, brightness * 1.23)
            bulb.glow.transparency = pow(brightness, 1.35) * 0.93
        }
    }
}
