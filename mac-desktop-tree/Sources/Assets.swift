import AppKit
import Metal
import SceneKit

enum Art {
    static func image(_ name: String) -> NSImage? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "png", subdirectory: "Artwork") else {
            return nil
        }
        return NSImage(contentsOf: url)
    }

    static func makeAssets(at url: URL) throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        guard let device = MTLCreateSystemDefaultDevice() else {
            throw CocoaError(.featureUnsupported)
        }
        let renderer = SCNRenderer(device: device, options: nil)
        for ornament in Ornament.catalog {
            let scene = SCNScene()
            scene.background.contents = NSColor.clear
            let model = ornament.model()
            scene.rootNode.addChildNode(model)
            let bounds = model.boundingBox
            let center = V3(Float(bounds.min.x + bounds.max.x), Float(bounds.min.y + bounds.max.y),
                            Float(bounds.min.z + bounds.max.z)) * 0.5
            let span = max(Float(bounds.max.x - bounds.min.x), Float(bounds.max.y - bounds.min.y))
            addStudioLights(to: scene, scale: 0.2)
            renderer.scene = scene
            renderer.pointOfView = camera(in: scene, distance: span * 2.28, target: center, rise: span * 0.43,
                                          horizontal: ornament == .sleigh ? span * 0.31 : span * 0.48)
            let image = renderer.snapshot(atTime: 0, with: CGSize(width: 180, height: 180), antialiasingMode: .multisampling4X)
            try save(image, to: url.appendingPathComponent(ornament.rawValue + ".png"))
        }

        let stage = TreeStage()
        stage.rotating.simdEulerAngles.y = -0.10
        renderer.scene = stage.scene
        renderer.pointOfView = stage.viewpoint
        let tree = renderer.snapshot(atTime: 1, with: CGSize(width: 700, height: 800), antialiasingMode: .multisampling4X)
        try save(tree, to: url.appendingPathComponent("tree.png"))

        let icon = NSImage(size: NSSize(width: 1024, height: 1024), flipped: false) { _ in
            NSGraphicsContext.saveGraphicsState()
            let rect = CGRect(x: 80, y: 80, width: 864, height: 864)
            let body = NSBezierPath(roundedRect: rect, xRadius: 195, yRadius: 195)
            let shadow = NSShadow()
            shadow.shadowColor = color(0x081816, alpha: 0.48)
            shadow.shadowBlurRadius = 32
            shadow.shadowOffset = CGSize(width: 0, height: -12)
            shadow.set()
            color(0x102824).setFill()
            body.fill()
            NSGraphicsContext.restoreGraphicsState()

            let gradient = NSGradient(starting: color(0x254D45), ending: color(0x102020))
            gradient?.draw(in: body, angle: -68)
            color(0xBFD8B9, alpha: 0.28).setStroke()
            body.lineWidth = 3
            body.stroke()
            let oval = NSBezierPath(ovalIn: CGRect(x: 158, y: 155, width: 708, height: 711))
            NSGradient(colorsAndLocations: (color(0x6FA892, alpha: 0.30), 0), (.clear, 0.8))?
                .draw(in: oval, relativeCenterPosition: .zero)
            for (x, y, radius) in [(252.0, 673.0, 27.0), (779, 752, 15), (742, 521, 10), (278, 443, 12), (684, 832, 9)] {
                sparkle(at: CGPoint(x: x, y: y), radius: radius, tint: color(0xFFE1A3, alpha: 0.75))
            }
            tree.draw(in: CGRect(x: 154, y: 113, width: 716, height: 818),
                      from: .zero, operation: .sourceOver, fraction: 1)
            return true
        }
        try save(icon, to: url.appendingPathComponent("icon.png"))
    }

    private static func save(_ image: NSImage, to url: URL) throws {
        guard let data = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: data),
              let png = bitmap.representation(using: .png, properties: [:]) else {
            throw CocoaError(.fileWriteUnknown, userInfo: [NSURLErrorKey: url])
        }
        try png.write(to: url)
    }
}

func sparkle(at center: CGPoint, radius: CGFloat, tint: NSColor) {
    let path = NSBezierPath()
    path.move(to: CGPoint(x: center.x, y: center.y + radius))
    for (x, y) in [(0.23, 0.23), (0.78, 0), (0.23, -0.23), (0, -1), (-0.23, -0.23),
                   (-0.78, 0), (-0.23, 0.23)] {
        path.line(to: CGPoint(x: center.x + x * radius, y: center.y + y * radius))
    }
    path.close()
    tint.setFill()
    path.fill()
}
