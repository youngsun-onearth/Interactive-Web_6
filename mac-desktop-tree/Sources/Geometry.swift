import AppKit
import SceneKit
import simd

typealias V3 = SIMD3<Float>
let turn = Float.pi * 2

func mix(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }
func vector(_ x: Float, _ y: Float, _ z: Float = 0) -> V3 { V3(x, y, z) }

func color(_ hex: UInt32, alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 255) / 255,
            green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: alpha)
}

enum Paint {
    static let gold = material(0xF4BC61, metal: 0.63, rough: 0.27)
    static let paleGold = material(0xFFE3A3, metal: 0.38, rough: 0.25)
    static let berry = material(0xBB2549, metal: 0.19, rough: 0.31)
    static let red = material(0xE74A60, metal: 0.27, rough: 0.30)
    static let cream = material(0xFFF0D7)
    static let snow = material(0xF3F8FF, rough: 0.62)
    static let ink = material(0x29253A)
    static let pine = material(0x176449)
    static let mint = material(0x63C8A1)
    static let blue = material(0x367CBC, metal: 0.38, rough: 0.30)
    static let lavender = material(0xA57AF3, metal: 0.26, rough: 0.26)
    static let pink = material(0xF783A0, rough: 0.34)
    static let biscuit = material(0xB76D3E)
    static let icing = material(0xFFEED4)
    static let cocoa = material(0x664030)

    static func material(_ hex: UInt32, metal: CGFloat = 0, rough: CGFloat = 0.46) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .physicallyBased
        material.diffuse.contents = color(hex)
        material.metalness.contents = metal
        material.roughness.contents = rough
        material.fresnelExponent = 1.6
        return material
    }
}

struct RandomStream {
    var state: UInt64

    mutating func value() -> Float {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Float((state >> 40) & 0xFFFFFF) / 16_777_216
    }

    mutating func range(_ lower: Float, _ upper: Float) -> Float {
        mix(lower, upper, value())
    }
}

@discardableResult
func part(_ parent: SCNNode, _ geometry: SCNGeometry, _ surface: SCNMaterial,
          _ position: V3 = .zero, scale: V3 = V3(repeating: 1)) -> SCNNode {
    geometry.firstMaterial = surface
    let node = SCNNode(geometry: geometry)
    node.simdPosition = position
    node.simdScale = scale
    parent.addChildNode(node)
    return node
}

@discardableResult
func ball(_ parent: SCNNode, _ radius: CGFloat, _ surface: SCNMaterial,
          _ position: V3 = .zero, scale: V3 = V3(repeating: 1), segments: Int = 20) -> SCNNode {
    let geometry = SCNSphere(radius: radius)
    geometry.segmentCount = segments
    return part(parent, geometry, surface, position, scale: scale)
}

@discardableResult
func box(_ parent: SCNNode, _ size: V3, _ surface: SCNMaterial,
         _ position: V3 = .zero, bevel: CGFloat = 0.025) -> SCNNode {
    let geometry = SCNBox(width: CGFloat(size.x), height: CGFloat(size.y), length: CGFloat(size.z), chamferRadius: bevel)
    geometry.chamferSegmentCount = 2
    return part(parent, geometry, surface, position)
}

@discardableResult
func ring(_ parent: SCNNode, _ radius: CGFloat, _ thickness: CGFloat,
          _ surface: SCNMaterial, _ position: V3 = .zero, upright: Bool = false) -> SCNNode {
    let geometry = SCNTorus(ringRadius: radius, pipeRadius: thickness)
    geometry.ringSegmentCount = 28
    geometry.pipeSegmentCount = 8
    let node = part(parent, geometry, surface, position)
    if upright { node.simdEulerAngles.x = .pi / 2 }
    return node
}

@discardableResult
func rod(_ parent: SCNNode, from a: V3, to b: V3, radius: CGFloat, _ surface: SCNMaterial) -> SCNNode {
    let direction = b - a
    let geometry = SCNCylinder(radius: radius, height: CGFloat(simd_length(direction)))
    geometry.radialSegmentCount = 8
    let node = part(parent, geometry, surface, (a + b) * 0.5)
    node.simdOrientation = simd_quatf(from: V3(0, 1, 0), to: simd_normalize(direction))
    return node
}

func outline(_ parent: SCNNode, _ points: [V3], radius: CGFloat, _ surface: SCNMaterial) {
    for (start, end) in zip(points, points.dropFirst()) {
        rod(parent, from: start, to: end, radius: radius, surface)
    }
}

func shape(_ parent: SCNNode, _ points: [CGPoint], depth: CGFloat, bevel: CGFloat,
           _ surface: SCNMaterial, at position: V3 = .zero) -> SCNNode {
    let path = NSBezierPath()
    path.move(to: points[0])
    for point in points.dropFirst() { path.line(to: point) }
    path.close()
    let geometry = SCNShape(path: path, extrusionDepth: depth)
    geometry.chamferRadius = bevel
    return part(parent, geometry, surface, position)
}

func star(_ parent: SCNNode, radius: Float, _ surface: SCNMaterial, at position: V3 = .zero,
          thickness: CGFloat? = nil) {
    let points = (0..<10).map { index -> CGPoint in
        let angle = Float.pi / 2 + Float(index) * .pi / 5
        let distance = radius * (index.isMultiple(of: 2) ? 1 : 0.46)
        return CGPoint(x: CGFloat(cos(angle) * distance), y: CGFloat(sin(angle) * distance))
    }
    let depth = thickness ?? CGFloat(radius * 0.31)
    _ = shape(parent, points, depth: depth, bevel: min(CGFloat(radius * 0.09), depth * 0.40),
              surface, at: position)
}

func addStudioLights(to scene: SCNScene, scale: Float = 1) {
    let ambient = SCNLight()
    ambient.type = .ambient
    ambient.color = color(0xC5DFFD)
    ambient.intensity = 400
    scene.rootNode.addChildNode(SCNNode())
    scene.rootNode.childNodes.last?.light = ambient

    let lights: [(V3, UInt32, CGFloat)] = [
        (V3(-4, 7, 6), 0xFFF0D7, 1050),
        (V3(5, 3.6, 4), 0xBFD6FF, 480),
        (V3(1, 5, -5), 0xD3FFE9, 920)
    ]
    for (position, tint, power) in lights {
        let light = SCNLight()
        light.type = .directional
        light.color = color(tint)
        light.intensity = power
        let node = SCNNode()
        node.light = light
        node.simdPosition = position * scale
        node.look(at: SCNVector3(0, 1.6 * scale, 0))
        scene.rootNode.addChildNode(node)
    }
}

func camera(in scene: SCNScene, distance: Float, target: V3, rise: Float,
            horizontal: Float = 0, fieldOfView: CGFloat = 30) -> SCNNode {
    let optics = SCNCamera()
    optics.fieldOfView = fieldOfView
    optics.projectionDirection = .vertical
    optics.zNear = 0.05
    optics.zFar = 60
    let node = SCNNode()
    node.camera = optics
    node.simdPosition = target + V3(horizontal, rise, distance)
    node.look(at: SCNVector3(target.x, target.y, target.z))
    scene.rootNode.addChildNode(node)
    return node
}

struct Mesh {
    var vertices: [SCNVector3] = []
    var normals: [SCNVector3] = []
    var indices: [UInt32] = []

    mutating func triangle(_ a: V3, _ b: V3, _ c: V3, outward: V3) {
        var normal = simd_cross(b - a, c - a)
        let flipped = simd_dot(normal, outward) < 0
        if flipped { normal = -normal }
        let length = simd_length(normal)
        guard length > 0.000001 else { return }
        let unit = normal / length
        let first = UInt32(vertices.count)
        for point in [a, flipped ? c : b, flipped ? b : c] {
            vertices.append(SCNVector3(point.x, point.y, point.z))
            normals.append(SCNVector3(unit.x, unit.y, unit.z))
        }
        indices.append(contentsOf: [first, first + 1, first + 2])
    }

    func geometry() -> SCNGeometry {
        let data = indices.withUnsafeBufferPointer { Data(buffer: $0) }
        let faces = SCNGeometryElement(data: data, primitiveType: .triangles,
                                       primitiveCount: indices.count / 3, bytesPerIndex: MemoryLayout<UInt32>.stride)
        return SCNGeometry(sources: [SCNGeometrySource(vertices: vertices), SCNGeometrySource(normals: normals)],
                           elements: [faces])
    }
}

func spun(_ profile: [(radius: Float, y: Float)], segments: Int = 56) -> SCNGeometry {
    var vertices: [SCNVector3] = []
    var normals: [SCNVector3] = []
    var indices: [UInt32] = []
    for (index, point) in profile.enumerated() {
        let previous = profile[max(0, index - 1)]
        let next = profile[min(profile.count - 1, index + 1)]
        let slope = simd_normalize(SIMD2(next.y - previous.y, previous.radius - next.radius))
        for slice in 0..<segments {
            let angle = Float(slice) * turn / Float(segments)
            let x = cos(angle)
            let z = sin(angle)
            vertices.append(SCNVector3(x * point.radius, point.y, z * point.radius))
            normals.append(SCNVector3(x * slope.x, slope.y, z * slope.x))
        }
    }
    for row in 0..<(profile.count - 1) {
        for slice in 0..<segments {
            let a = UInt32(row * segments + slice)
            let b = UInt32(row * segments + (slice + 1) % segments)
            let c = a + UInt32(segments)
            let d = b + UInt32(segments)
            indices.append(contentsOf: [a, c, b, b, c, d])
        }
    }
    let data = indices.withUnsafeBufferPointer { Data(buffer: $0) }
    let faces = SCNGeometryElement(data: data, primitiveType: .triangles,
                                   primitiveCount: indices.count / 3, bytesPerIndex: MemoryLayout<UInt32>.stride)
    return SCNGeometry(sources: [SCNGeometrySource(vertices: vertices), SCNGeometrySource(normals: normals)],
                       elements: [faces])
}

func cubicCurve(_ a: V3, _ b: V3, _ c: V3, _ d: V3, steps: Int) -> [V3] {
    (0...steps).map { index in
        let t = Float(index) / Float(steps)
        let s = 1 - t
        return a * (s * s * s) + b * (3 * t * s * s) + c * (3 * t * t * s) + d * (t * t * t)
    }
}

func tube(along points: [V3], radius: Float) -> SCNGeometry {
    var mesh = Mesh()
    for (a, b) in zip(points, points.dropFirst()) {
        let difference = b - a
        guard simd_length_squared(difference) > 0.0000001 else { continue }
        let axis = simd_normalize(difference)
        let reference = abs(axis.y) < 0.94 ? V3(0, 1, 0) : V3(1, 0, 0)
        let side = simd_normalize(simd_cross(axis, reference)) * radius
        let up = simd_cross(axis, side)
        let offsets = [side, up, -side, -up]
        for index in offsets.indices {
            let first = offsets[index]
            let second = offsets[(index + 1) % offsets.count]
            mesh.triangle(a + first, a + second, b + second, outward: first + second)
            mesh.triangle(a + first, b + second, b + first, outward: first + second)
        }
    }
    return mesh.geometry()
}
