import AppKit
import SceneKit

enum Ornament: String, CaseIterable, Codable {
    case lights, lightsWarm
    case tinselGold, tinselRed, tinselBlue, tinselGreen, tinselPink, tinselSilver
    case snowman, santa, rudolph, sleigh
    case cookieClassic, cookieBow, cookieCocoa, cookieMint, cookieCrown
    case giftRuby, giftMint, giftBlue
    case starGold, starIce, starRose, starLavender
    case baubleRuby, baubleMint, baubleNight
    case candy, bell, snowflake, mitten, wreath, drum, stocking, mushroom, cottage
    case shortcut
    case moon // Read and discard the retired ornament from older saved layouts.

    static let catalog = allCases.filter { $0 != .moon && $0 != .shortcut }

    var isLightString: Bool { self == .lights || self == .lightsWarm }

    var tinselTint: UInt32? {
        switch self {
        case .tinselGold: return 0xEABB39
        case .tinselRed: return 0xE34254
        case .tinselBlue: return 0x416AFF
        case .tinselGreen: return 0x30B962
        case .tinselPink: return 0xEE51A3
        case .tinselSilver: return 0xCAD9EC
        default: return nil
        }
    }

    var title: String {
        switch self {
        case .lights: return "컬러 꼬마전구줄"
        case .lightsWarm: return "따뜻한 노란 꼬마전구줄"
        case .tinselGold: return "금색 반짝이줄"
        case .tinselRed: return "빨간 반짝이줄"
        case .tinselBlue: return "파란 반짝이줄"
        case .tinselGreen: return "초록 반짝이줄"
        case .tinselPink: return "분홍 반짝이줄"
        case .tinselSilver: return "은색 반짝이줄"
        case .snowman: return "눈사람"
        case .santa: return "산타 얼굴"
        case .rudolph: return "루돌프 얼굴"
        case .sleigh: return "루돌프와 썰매"
        case .cookieClassic: return "단추 쿠키"
        case .cookieBow: return "리본 쿠키"
        case .cookieCocoa: return "코코아 쿠키"
        case .cookieMint: return "민트 쿠키"
        case .cookieCrown: return "왕관 쿠키"
        case .giftRuby: return "루비 선물"
        case .giftMint: return "민트 선물"
        case .giftBlue: return "파란 선물"
        case .starGold: return "황금 큰별"
        case .starIce: return "얼음 별"
        case .starRose: return "분홍 미니별"
        case .starLavender: return "보라 큰별"
        case .baubleRuby: return "루비 장식볼"
        case .baubleMint: return "민트 장식볼"
        case .baubleNight: return "밤하늘 장식볼"
        case .candy: return "지팡이 사탕"
        case .bell: return "황금 방울"
        case .snowflake: return "눈꽃"
        case .mitten: return "벙어리장갑"
        case .wreath: return "겨울 리스"
        case .drum: return "미니 북"
        case .stocking: return "크리스마스 양말"
        case .shortcut: return "바로가기"
        case .moon: return "초승달"
        case .mushroom: return "눈 덮인 버섯"
        case .cottage: return "숲속 오두막"
        }
    }

    var attachmentScale: Float {
        switch self {
        case .sleigh: return 0.93
        case .shortcut: return 0.98
        case .starRose: return 0.56
        case .starIce: return 0.69
        case .starLavender: return 0.87
        default: return 0.79
        }
    }

    func model() -> SCNNode {
        let node = SCNNode()
        switch self {
        case .lights, .lightsWarm: makeLightPreview(node, warm: self == .lightsWarm)
        case .tinselGold, .tinselRed, .tinselBlue, .tinselGreen, .tinselPink, .tinselSilver:
            if let tint = tinselTint { makeTinselPreview(node, tint: tint) }
        case .snowman: makeSnowman(node)
        case .santa: makeSanta(node)
        case .rudolph: makeReindeerFace(node)
        case .sleigh: makeSleigh(node)
        case .cookieClassic, .cookieBow, .cookieCocoa, .cookieMint, .cookieCrown: makeCookie(node, self)
        case .giftRuby: gift(node, body: Paint.berry, ribbon: Paint.gold)
        case .giftMint: gift(node, body: Paint.mint, ribbon: Paint.cream)
        case .giftBlue: gift(node, body: Paint.blue, ribbon: Paint.paleGold)
        case .starGold: star(node, radius: 0.27, Paint.gold)
        case .starIce: star(node, radius: 0.25, Paint.blue)
        case .starRose: star(node, radius: 0.24, Paint.pink)
        case .starLavender: star(node, radius: 0.25, Paint.lavender)
        case .baubleRuby: bauble(node, body: Paint.berry, stripe: Paint.paleGold)
        case .baubleMint: bauble(node, body: Paint.mint, stripe: Paint.cream)
        case .baubleNight: bauble(node, body: Paint.blue, stripe: Paint.paleGold)
        case .candy: makeCandy(node)
        case .bell: makeBell(node)
        case .snowflake: makeSnowflake(node)
        case .mitten: makeMitten(node)
        case .wreath: makeWreath(node)
        case .drum: makeDrum(node)
        case .stocking: makeStocking(node)
        case .moon, .shortcut: break
        case .mushroom: makeMushroom(node)
        case .cottage: makeCottage(node)
        }
        return node
    }
}

private func eyes(_ node: SCNNode, y: Float, z: Float, gap: Float = 0.055) {
    for x in [-gap, gap] {
        ball(node, 0.021, Paint.ink, V3(x, y, z), scale: V3(0.82, 1.14, 0.76), segments: 12)
        ball(node, 0.006, Paint.cream, V3(x - 0.004, y + 0.006, z + 0.015), segments: 8)
    }
}

private func bow(_ node: SCNNode, _ origin: V3, _ size: Float, _ surface: SCNMaterial) {
    for sign: Float in [-1, 1] {
        let loop = ring(node, CGFloat(size * 0.39), CGFloat(size * 0.13), surface,
                        origin + V3(sign * size * 0.46, size * 0.14, 0), upright: true)
        loop.simdScale = V3(1.25, 0.75, 1)
        loop.simdEulerAngles.z = sign * 0.43
    }
    ball(node, CGFloat(size * 0.21), surface, origin, scale: V3(1.06, 0.95, 0.80))
}

private func makeSnowman(_ node: SCNNode) {
    ball(node, 0.165, Paint.snow, V3(0, -0.105, 0), scale: V3(1.12, 1, 0.91))
    ball(node, 0.113, Paint.snow, V3(0, 0.114, 0.015))
    ring(node, 0.092, 0.024, Paint.berry, V3(0, 0.035, 0.01))
    let scarf = box(node, V3(0.058, 0.139, 0.029), Paint.berry, V3(0.071, -0.027, 0.115), bevel: 0.014)
    scarf.simdEulerAngles.z = 0.21
    for y: Float in [-0.055, -0.124, -0.189] {
        ball(node, 0.015, Paint.ink, V3(-0.023, y, 0.153), segments: 12)
    }
    eyes(node, y: 0.141, z: 0.118, gap: 0.04)
    let nose = part(node, SCNCone(topRadius: 0.003, bottomRadius: 0.029, height: 0.086), Paint.material(0xFF8C46),
                    V3(0.017, 0.103, 0.151))
    nose.simdOrientation = simd_quatf(from: V3(0, 1, 0), to: simd_normalize(V3(0.45, -0.17, 1)))
    part(node, SCNCylinder(radius: 0.127, height: 0.021), Paint.ink, V3(0, 0.203, 0.015))
    part(node, SCNCylinder(radius: 0.074, height: 0.083), Paint.ink, V3(0, 0.247, 0.015))
    ring(node, 0.075, 0.011, Paint.red, V3(0, 0.218, 0.015))
    for sign: Float in [-1, 1] {
        rod(node, from: V3(sign * 0.133, -0.066, 0.015), to: V3(sign * 0.25, 0.025, 0.048), radius: 0.012, Paint.cocoa)
    }
}

private func makeSanta(_ node: SCNNode) {
    let skin = Paint.material(0xF5AA82)
    ball(node, 0.167, skin, V3(0, 0, 0), scale: V3(1, 1, 0.70))
    ball(node, 0.151, Paint.cream, V3(0, -0.111, 0.047), scale: V3(1, 1.05, 0.62))
    for sign: Float in [-1, 1] {
        ball(node, 0.060, Paint.cream, V3(sign * 0.048, -0.055, 0.128), scale: V3(1.12, 0.51, 0.40))
        ball(node, 0.026, Paint.pink, V3(sign * 0.105, -0.014, 0.106), scale: V3(1, 0.77, 0.40))
    }
    eyes(node, y: 0.041, z: 0.111)
    ball(node, 0.034, skin, V3(0, -0.019, 0.143))
    ball(node, 0.172, Paint.cream, V3(0, 0.105, 0), scale: V3(1.04, 0.24, 0.73))
    let cap = part(node, SCNCone(topRadius: 0.019, bottomRadius: 0.154, height: 0.196), Paint.berry,
                   V3(0.022, 0.181, 0), scale: V3(1, 1, 0.73))
    cap.simdEulerAngles.z = -0.31
    ball(node, 0.047, Paint.cream, V3(0.066, 0.278, 0.005))
}

private func makeReindeerFace(_ node: SCNNode) {
    ball(node, 0.147, Paint.biscuit, V3(0, -0.037, 0), scale: V3(1, 1.07, 0.72))
    ball(node, 0.090, Paint.cream, V3(0, -0.107, 0.067), scale: V3(1.15, 0.72, 0.65))
    eyes(node, y: -0.01, z: 0.105, gap: 0.062)
    let nose = ball(node, 0.048, Paint.red, V3(0, -0.091, 0.138), scale: V3(1.18, 0.87, 0.72))
    nose.geometry?.firstMaterial = Paint.material(0xE63648, metal: 0.36, rough: 0.25)
    for sign: Float in [-1, 1] {
        let ear = ball(node, 0.068, Paint.biscuit, V3(sign * 0.156, 0.045, -0.008), scale: V3(1.25, 0.56, 0.58))
        ear.simdEulerAngles.z = sign * 0.40
        let inside = ball(node, 0.055, Paint.pink, V3(sign * 0.158, 0.048, 0.025), scale: V3(1, 0.40, 0.34))
        inside.simdEulerAngles.z = sign * 0.40
        let fork = V3(sign * 0.136, 0.190, -0.025)
        outline(node, [V3(sign * 0.080, 0.062, -0.02), fork, V3(sign * 0.151, 0.269, -0.034)], radius: 0.016, Paint.cocoa)
        rod(node, from: fork, to: V3(sign * 0.202, 0.23, -0.016), radius: 0.013, Paint.cocoa)
        rod(node, from: V3(sign * 0.104, 0.144, -0.024), to: V3(sign * 0.080, 0.226, -0.002), radius: 0.011, Paint.cocoa)
    }
}

private func makeSleigh(_ node: SCNNode) {
    let carriage = SCNNode()
    node.addChildNode(carriage)
    carriage.simdPosition = V3(-0.155, -0.062, 0)
    box(carriage, V3(0.245, 0.100, 0.177), Paint.berry, V3(0, 0.016, 0))
    for z: Float in [-0.09, 0.09] {
        _ = shape(carriage, [CGPoint(x: -0.132, y: 0.122), CGPoint(x: -0.078, y: 0.076),
                             CGPoint(x: 0.088, y: 0.046), CGPoint(x: 0.142, y: 0.082),
                             CGPoint(x: 0.119, y: -0.042), CGPoint(x: -0.133, y: -0.042)],
                  depth: 0.023, bevel: 0.013, Paint.red, at: V3(0, 0, z))
        outline(carriage, [V3(-0.143, -0.088, z), V3(0.103, -0.088, z), V3(0.152, -0.067, z),
                           V3(0.177, -0.019, z)], radius: 0.014, Paint.gold)
        for x: Float in [-0.095, 0.067] {
            rod(carriage, from: V3(x, -0.083, z), to: V3(x, -0.026, z), radius: 0.009, Paint.gold)
        }
    }
    let parcel = SCNNode()
    carriage.addChildNode(parcel)
    gift(parcel, body: Paint.mint, ribbon: Paint.gold)
    parcel.simdScale = V3(repeating: 0.30)
    parcel.simdPosition = V3(-0.04, 0.112, 0)

    ball(node, 0.073, Paint.biscuit, V3(0.150, -0.013, 0), scale: V3(1.46, 0.84, 0.75))
    rod(node, from: V3(0.19, -0.016, 0), to: V3(0.225, 0.089, 0), radius: 0.038, Paint.biscuit)
    ball(node, 0.048, Paint.biscuit, V3(0.236, 0.099, 0), scale: V3(1.30, 0.92, 0.85))
    ball(node, 0.020, Paint.red, V3(0.289, 0.089, 0.006))
    ball(node, 0.009, Paint.ink, V3(0.25, 0.114, 0.032), segments: 10)
    for z: Float in [-0.04, 0.04] {
        for x: Float in [0.085, 0.207] {
            outline(node, [V3(x, -0.024, z), V3(x - 0.022, -0.091, z),
                           V3(x + 0.024, -0.146, z)], radius: 0.012, Paint.cocoa)
        }
        outline(node, [V3(0.221, 0.125, z * 0.65), V3(0.197, 0.171, z), V3(0.197, 0.202, z)],
                radius: 0.010, Paint.cocoa)
        rod(node, from: V3(0.203, 0.16, z), to: V3(0.231, 0.185, z), radius: 0.008, Paint.cocoa)
        rod(node, from: V3(-0.10, -0.008, z * 2), to: V3(0.211, 0.050, z), radius: 0.006, Paint.gold)
    }
}

private func makeCookie(_ node: SCNNode, _ kind: Ornament) {
    let dough = kind == .cookieCocoa ? Paint.cocoa : Paint.biscuit
    let flat = V3(1, 1, 0.38)
    ball(node, 0.108, dough, V3(0, 0.137, 0), scale: flat)
    ball(node, 0.117, dough, V3(0, -0.011, 0), scale: V3(0.88, 1.14, 0.38))
    for sign: Float in [-1, 1] {
        let arm = ball(node, 0.067, dough, V3(sign * 0.114, 0.014, 0), scale: V3(1.56, 0.66, 0.60))
        arm.simdEulerAngles.z = sign * -0.42
        let leg = ball(node, 0.074, dough, V3(sign * 0.060, -0.148, 0), scale: V3(0.83, 1.47, 0.51))
        leg.simdEulerAngles.z = sign * 0.32
        let x = sign * 0.136
        outline(node, [V3(x - 0.021, 0.017, 0.033), V3(x, 0.038, 0.040), V3(x + 0.020, 0.016, 0.034)],
                radius: 0.008, Paint.icing)
        ball(node, 0.015, Paint.pink, V3(sign * 0.058, 0.123, 0.035), scale: V3(1, 0.64, 0.35), segments: 12)
    }
    for x: Float in [-0.036, 0.036] {
        ball(node, 0.013, Paint.icing, V3(x, 0.155, 0.040), segments: 12)
    }
    outline(node, [V3(-0.031, 0.119, 0.041), V3(-0.015, 0.104, 0.047), V3(0.015, 0.104, 0.047),
                   V3(0.031, 0.119, 0.041)], radius: 0.006, Paint.icing)
    let accent: SCNMaterial
    switch kind {
    case .cookieBow: accent = Paint.pink
    case .cookieCocoa: accent = Paint.cream
    case .cookieMint: accent = Paint.mint
    case .cookieCrown: accent = Paint.gold
    default: accent = Paint.red
    }
    for y: Float in [0.002, -0.047, -0.093] {
        ball(node, 0.016, accent, V3(0, y, 0.048), segments: 12)
    }
    if kind == .cookieBow || kind == .cookieMint {
        bow(node, V3(0, 0.067, 0.052), 0.067, accent)
    }
    if kind == .cookieCrown {
        _ = shape(node, [CGPoint(x: -0.078, y: 0), CGPoint(x: -0.081, y: 0.067), CGPoint(x: -0.033, y: 0.042),
                         CGPoint(x: 0, y: 0.087), CGPoint(x: 0.034, y: 0.044), CGPoint(x: 0.081, y: 0.067),
                         CGPoint(x: 0.075, y: 0)], depth: 0.037, bevel: 0.006, Paint.gold, at: V3(0, 0.211, 0.009))
    }
}

private func gift(_ node: SCNNode, body: SCNMaterial, ribbon: SCNMaterial) {
    box(node, V3(0.33, 0.27, 0.28), body, V3(0, -0.065, 0))
    box(node, V3(0.36, 0.074, 0.305), body, V3(0, 0.081, 0), bevel: 0.018)
    box(node, V3(0.071, 0.338, 0.311), ribbon, V3(0, -0.037, 0), bevel: 0.009)
    box(node, V3(0.362, 0.338, 0.065), ribbon, V3(0, -0.037, 0), bevel: 0.009)
    bow(node, V3(0, 0.148, 0.024), 0.131, ribbon)
}

private func bauble(_ node: SCNNode, body: SCNMaterial, stripe: SCNMaterial) {
    ball(node, 0.195, body, V3(0, -0.025, 0), segments: 28)
    for y: Float in [-0.109, 0.044] {
        let radius = sqrt(0.195 * 0.195 - (y + 0.025) * (y + 0.025))
        ring(node, CGFloat(radius), 0.011, stripe, V3(0, y, 0))
    }
    for index in 0..<8 {
        let angle = Float(index) * turn / 8
        ball(node, 0.014, stripe, V3(cos(angle) * 0.196, -0.028, sin(angle) * 0.196), segments: 9)
    }
    part(node, SCNCylinder(radius: 0.059, height: 0.048), Paint.gold, V3(0, 0.177, 0))
    ring(node, 0.035, 0.009, Paint.gold, V3(0, 0.220, 0), upright: true)
}

private func makeCandy(_ node: SCNNode) {
    var points = (0...10).map { V3(-0.091, -0.242 + Float($0) * 0.028, 0) }
    for index in 1...15 {
        let angle = .pi - Float(index) * .pi / 15
        points.append(V3(0.029 + cos(angle) * 0.12, 0.038 + sin(angle) * 0.12, 0))
    }
    for (index, endpoints) in zip(points, points.dropFirst()).enumerated() {
        let surface = index / 2 % 3 == 1 ? Paint.red : Paint.cream
        rod(node, from: endpoints.0, to: endpoints.1, radius: 0.04, surface)
        ball(node, 0.04, surface, endpoints.1, segments: 12)
    }
    ball(node, 0.04, Paint.cream, points[0], segments: 12)
}

private func makeBell(_ node: SCNNode) {
    let profile: [(Float, Float)] = [(0.001, -0.052), (0.148, -0.131), (0.174, -0.138),
                                         (0.151, -0.096), (0.118, -0.032), (0.099, 0.061),
                                         (0.078, 0.120), (0.047, 0.151), (0.001, 0.166)]
    part(node, spun(profile), Paint.gold)
    ring(node, 0.169, 0.016, Paint.paleGold, V3(0, -0.133, 0))
    ball(node, 0.045, Paint.gold, V3(0, -0.164, 0), segments: 14)
    ring(node, 0.037, 0.011, Paint.gold, V3(0, 0.181, 0), upright: true)
    bow(node, V3(0, 0.147, 0.063), 0.110, Paint.berry)
}

private func makeSnowflake(_ node: SCNNode) {
    let frost = Paint.material(0xBFEAFF, metal: 0.37, rough: 0.28)
    ball(node, 0.064, frost, scale: V3(1, 1, 0.54))
    for index in 0..<6 {
        let angle = Float(index) * turn / 6 + .pi / 2
        let direction = V3(cos(angle), sin(angle), 0)
        let side = V3(-direction.y, direction.x, 0)
        rod(node, from: direction * 0.033, to: direction * 0.238, radius: 0.017, frost)
        for sign: Float in [-1, 1] {
            rod(node, from: direction * 0.109, to: direction * 0.168 + side * sign * 0.049, radius: 0.014, frost)
            rod(node, from: direction * 0.165, to: direction * 0.209 + side * sign * 0.040, radius: 0.012, frost)
        }
        ball(node, 0.021, frost, direction * 0.233, segments: 10)
    }
}

private func makeMitten(_ node: SCNNode) {
    ball(node, 0.158, Paint.berry, V3(0.011, 0.044, 0), scale: V3(0.83, 1.27, 0.59))
    let thumb = ball(node, 0.075, Paint.berry, V3(-0.114, 0.003, 0.005), scale: V3(0.85, 1.38, 0.85))
    thumb.simdEulerAngles.z = 0.52
    box(node, V3(0.240, 0.092, 0.171), Paint.cream, V3(0.016, -0.153, 0), bevel: 0.032)
    star(node, radius: 0.071, Paint.cream, at: V3(0.028, 0.064, 0.092))
}

private func makeWreath(_ node: SCNNode) {
    ring(node, 0.150, 0.047, Paint.pine, upright: true)
    for index in 0..<24 {
        let angle = Float(index) * turn / 24
        let p = V3(cos(angle), sin(angle), 0)
        let sprig = ball(node, 0.058, index.isMultiple(of: 3) ? Paint.mint : Paint.pine,
                         p * 0.159 + V3(0, 0, 0.025), scale: V3(1.35, 0.54, 0.65), segments: 11)
        sprig.simdEulerAngles.z = angle + 0.5
        if index.isMultiple(of: 3) {
            ball(node, 0.019, Paint.red, p * 0.147 + V3(0, 0, 0.069), segments: 11)
        }
    }
    bow(node, V3(0, -0.135, 0.072), 0.145, Paint.berry)
}

private func makeDrum(_ node: SCNNode) {
    part(node, SCNCylinder(radius: 0.149, height: 0.232), Paint.berry)
    for y: Float in [-0.126, 0.126] {
        part(node, SCNCylinder(radius: 0.151, height: 0.029), Paint.cream, V3(0, y, 0))
        ring(node, 0.147, 0.018, Paint.gold, V3(0, y, 0))
    }
    for index in 0..<12 {
        let a = Float(index) * turn / 12
        let b = Float(index + 1) * turn / 12
        let y: Float = index.isMultiple(of: 2) ? 0.10 : -0.10
        rod(node, from: V3(cos(a) * 0.157, y, sin(a) * 0.157),
            to: V3(cos(b) * 0.157, -y, sin(b) * 0.157), radius: 0.010, Paint.paleGold)
    }
    rod(node, from: V3(-0.15, 0.18, -0.039), to: V3(0.114, 0.175, 0.080), radius: 0.012, Paint.biscuit)
    rod(node, from: V3(0.145, 0.20, -0.054), to: V3(-0.116, 0.182, 0.074), radius: 0.012, Paint.biscuit)
}

private func makeStocking(_ node: SCNNode) {
    let ankle = ball(node, 0.115, Paint.red, V3(-0.033, 0.021, 0), scale: V3(0.86, 1.62, 0.66))
    ankle.simdEulerAngles.z = -0.15
    let foot = ball(node, 0.105, Paint.berry, V3(0.039, -0.137, 0.001), scale: V3(1.43, 0.75, 0.75))
    foot.simdEulerAngles.z = 0.17
    box(node, V3(0.232, 0.093, 0.171), Paint.cream, V3(-0.045, 0.160, 0), bevel: 0.032)
    star(node, radius: 0.064, Paint.paleGold, at: V3(-0.034, 0.040, 0.079))
}

private func makeMushroom(_ node: SCNNode) {
    ball(node, 0.10, Paint.cream, V3(0, -0.085, 0), scale: V3(0.74, 1.38, 0.69))
    ball(node, 0.192, Paint.berry, V3(0, 0.053, 0), scale: V3(1, 0.66, 0.92))
    ball(node, 0.161, Paint.snow, V3(-0.016, 0.130, -0.010), scale: V3(0.96, 0.43, 0.87))
    for (x, y, z): (Float, Float, Float) in [(-0.091, 0.063, 0.142), (0.019, 0.046, 0.171), (0.114, 0.095, 0.125)] {
        ball(node, 0.023, Paint.cream, V3(x, y, z), scale: V3(1, 0.82, 0.42), segments: 12)
    }
}

private func makeCottage(_ node: SCNNode) {
    box(node, V3(0.313, 0.241, 0.232), Paint.biscuit, V3(0, -0.066, 0), bevel: 0.019)
    _ = shape(node, [CGPoint(x: -0.203, y: 0.035), CGPoint(x: 0, y: 0.237), CGPoint(x: 0.203, y: 0.035)],
              depth: 0.27, bevel: 0.018, Paint.berry)
    for sign: Float in [-1, 1] {
        let roof = box(node, V3(0.272, 0.038, 0.30), Paint.snow, V3(sign * 0.098, 0.147, 0), bevel: 0.014)
        roof.simdEulerAngles.z = sign * -0.78
        box(node, V3(0.058, 0.067, 0.023), Paint.paleGold, V3(sign * 0.091, -0.054, 0.122), bevel: 0.009)
    }
    box(node, V3(0.069, 0.105, 0.025), Paint.cocoa, V3(0, -0.129, 0.119), bevel: 0.014)
    box(node, V3(0.046, 0.114, 0.055), Paint.biscuit, V3(0.098, 0.190, -0.050), bevel: 0.008)
}

private func makeLightPreview(_ node: SCNNode, warm: Bool) {
    var points: [V3] = []
    for index in 0...44 {
        let angle = Float(index) / 44 * turn * 1.22
        points.append(V3(cos(angle) * 0.192, sin(angle) * 0.143, sin(angle + 0.64) * 0.08))
    }
    outline(node, points, radius: 0.012, Paint.pine)
    let amber = Paint.material(0xFFD284, rough: 0.23)
    amber.emission.contents = color(0xFFD080)
    amber.emission.intensity = 0.50
    let colors = warm ? [amber] : [Paint.paleGold, Paint.red, Paint.mint, Paint.blue, Paint.lavender]
    for index in stride(from: 0, through: 42, by: 6) {
        let point = points[index]
        let bulb = ball(node, 0.046, colors[index / 6 % colors.count], point + V3(0, 0, 0.027),
                        scale: V3(0.86, 1.1, 0.85), segments: 16)
        bulb.simdEulerAngles.z = Float(index) * 0.3
    }
}
