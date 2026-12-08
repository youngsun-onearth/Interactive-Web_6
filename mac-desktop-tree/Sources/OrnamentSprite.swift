import AppKit

private final class OrnamentImage: NSView {
    let image: NSImage
    var rotation: CGFloat = 0

    init(_ image: NSImage, frame: CGRect) {
        self.image = image
        super.init(frame: frame)
    }

    required init?(coder: NSCoder) { nil }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(x: bounds.midX, y: bounds.midY)
        context.rotate(by: rotation)
        let side = bounds.width * 0.73
        image.draw(in: CGRect(x: -side / 2, y: -side / 2, width: side, height: side),
                   from: .zero, operation: .sourceOver, fraction: 1)
    }
}

final class OrnamentSprite {
    private let window: NSWindow
    private let artwork: OrnamentImage
    private let size: CGFloat
    private var center: CGPoint = .zero

    init(image: NSImage, scale: CGFloat, level: NSWindow.Level) {
        size = 84 * scale
        let frame = CGRect(x: 0, y: 0, width: size, height: size)
        artwork = OrnamentImage(image, frame: frame)
        window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.animationBehavior = .none
        window.level = level
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        artwork.wantsLayer = true
        window.contentView = artwork
    }

    func follow(_ pointer: CGPoint) {
        move(to: CGPoint(x: pointer.x + size * 0.21, y: pointer.y - size * 0.25))
        if !window.isVisible { window.orderFrontRegardless() }
    }

    func drop(at time: TimeInterval, floor: CGFloat) -> FallingOrnament {
        FallingOrnament(sprite: self, origin: center, time: time, floor: floor)
    }

    fileprivate func animate(center: CGPoint, spin: CGFloat, opacity: CGFloat) {
        artwork.rotation = spin
        artwork.needsDisplay = true
        window.alphaValue = opacity
        move(to: center)
    }

    private func move(to center: CGPoint) {
        self.center = center
        window.setFrameOrigin(CGPoint(x: center.x - size / 2, y: center.y - size / 2))
    }

    func close() { window.close() }
}

struct FallingOrnament {
    let sprite: OrnamentSprite
    let origin: CGPoint
    let time: TimeInterval
    let floor: CGFloat

    func advance(to now: TimeInterval) -> Bool {
        let elapsed = CGFloat(now - time)
        let y = origin.y - 80 * elapsed - 930 * elapsed * elapsed
        guard elapsed < 0.86, y > floor - 40 else {
            sprite.close()
            return false
        }
        let fade = max(0, min(1, (elapsed - 0.30) / 0.56))
        sprite.animate(center: CGPoint(x: origin.x + 20 * elapsed, y: y),
                       spin: -elapsed * 2.9, opacity: 1 - fade * fade)
        return true
    }
}
