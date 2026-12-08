import AppKit
import SceneKit
import simd

func addTinsel(to node: SCNNode, path: [V3], tint: UInt32, seed: UInt64, thumbnail: Bool = false) {
    let colorFoil = [
        Paint.material(tint, metal: 0.85, rough: 0.23),
        Paint.material(tint, metal: 0.72, rough: 0.34),
        Paint.material(tint, metal: 0.52, rough: 0.24)
    ]
    let silverFoil = Paint.material(0xD8E6F3, metal: 0.78, rough: 0.29)
    var ribbons = Array(repeating: Mesh(), count: colorFoil.count)
    var flakes = Mesh()
    var random = RandomStream(state: seed)
    let density = thumbnail ? 7 : 6
    let size: Float = thumbnail ? 0.77 : 1
    let flakeSpacing = thumbnail ? 9 : 15

    for index in 0..<(path.count - 1) {
        let a = path[index]
        let b = path[index + 1]
        let tangent = simd_normalize(b - a)
        let side = simd_normalize(simd_cross(tangent, V3(0, 1, 0)))
        let up = simd_cross(side, tangent)
        for _ in 0..<density {
            let angle = random.range(0, turn)
            let radial = side * cos(angle) + up * sin(angle)
            let around = simd_cross(tangent, radial)
            let reach = random.range(0.044, 0.103) * size
            let width = random.range(0.005, 0.012) * size
            let center = a + (b - a) * random.value() + radial * 0.018 * size
            let baseWidth = (tangent * 0.72 + around * random.range(-0.65, 0.65)) * width
            let tipDirection = (tangent * random.range(-0.59, 0.72) + radial) * reach
            let middle = center + tipDirection * 0.60 + around * random.range(-0.026, 0.027) * size
            let tip = center + tipDirection + around * random.range(-0.040, 0.040) * size
            let normal = simd_cross(baseWidth, tipDirection)
            let slot = Int(random.range(0, Float(colorFoil.count)))
            ribbons[slot].triangle(center - baseWidth, center + baseWidth, middle + baseWidth * 0.95, outward: normal)
            ribbons[slot].triangle(center - baseWidth, middle + baseWidth * 0.95, middle - baseWidth, outward: normal)
            ribbons[slot].triangle(middle - baseWidth, middle + baseWidth * 0.95, tip + around * width * 0.56, outward: normal)
            ribbons[slot].triangle(middle - baseWidth, tip + around * width * 0.56, tip - around * width * 0.50, outward: normal)
        }

        if index % flakeSpacing == flakeSpacing / 2 {
            let tilt = random.range(-0.61, 0.61)
            let radial = side * (index % 2 == 0 ? 1 : -1)
            let vertical = V3(0, 1, 0) * cos(tilt) + radial * sin(tilt)
            let center = a + radial * (0.088 * size) - V3(0, 0.050 * size, 0)
            stampFlake(&flakes, center: center, horizontal: tangent, vertical: vertical,
                       radius: random.range(0.066, 0.093) * size)
        }
    }

    part(node, tube(along: path, radius: 0.026 * size), colorFoil[1])
    for (batch, surface) in zip(ribbons, colorFoil) {
        surface.isDoubleSided = true
        part(node, batch.geometry(), surface)
    }
    silverFoil.isDoubleSided = true
    part(node, flakes.geometry(), silverFoil)
}

private func stampFlake(_ mesh: inout Mesh, center: V3, horizontal: V3, vertical: V3, radius: Float) {
    let normal = simd_cross(horizontal, vertical)
    for arm in 0..<6 {
        let angle = Float(arm) * turn / 6
        let direction = horizontal * cos(angle) + vertical * sin(angle)
        let side = -horizontal * sin(angle) + vertical * cos(angle)
        let tip = center + direction * radius
        let rootA = center - side * radius * 0.10
        let rootB = center + side * radius * 0.10
        let endA = tip - direction * radius * 0.15 - side * radius * 0.075
        let endB = tip - direction * radius * 0.15 + side * radius * 0.075
        mesh.triangle(rootA, rootB, endB, outward: normal)
        mesh.triangle(rootA, endB, endA, outward: normal)
        mesh.triangle(endA, endB, tip, outward: normal)
        for sign: Float in [-1, 1] {
            let root = center + direction * (radius * 0.51)
            let edge = center + direction * radius * 0.82 + side * sign * radius * 0.31
            let branch = side * sign * radius * 0.077
            mesh.triangle(root, root + direction * radius * 0.17, edge, outward: normal)
            mesh.triangle(root, edge, edge + branch - direction * radius * 0.15, outward: normal)
        }
    }
}

func makeTinselPreview(_ node: SCNNode, tint: UInt32) {
    let path = (0...44).map { index -> V3 in
        let t = Float(index) / 44
        return V3(mix(-0.24, 0.24, t), 0.145 * sin(turn * t * 0.78 - 0.90),
                  0.10 * cos(t * turn * 0.72))
    }
    addTinsel(to: node, path: path, tint: tint, seed: 0x9C4B2FDA, thumbnail: true)
}
