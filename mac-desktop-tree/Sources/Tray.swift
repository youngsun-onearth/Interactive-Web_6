import AppKit

final class OrnamentTray: NSView {
    static let height: CGFloat = 74
    private static let footprint: CGFloat = 64
    private static let stride: CGFloat = 69
    private var images: [Ornament: NSImage] = [:]

    let items = Ornament.catalog
    var magnification: CGFloat = 1
    var hovering: Int? {
        didSet { if oldValue != hovering { needsDisplay = true } }
    }

    private var offset: CGFloat = 0
    private var cycleWidth: CGFloat { CGFloat(items.count) * Self.stride }
    private var drawingWidth: CGFloat { bounds.width / magnification }

    override var isOpaque: Bool { false }

    func animate(delta: CGFloat) { scroll(by: delta * 32) }

    func scroll(by distance: CGFloat) {
        offset = (offset + distance).truncatingRemainder(dividingBy: cycleWidth)
        if offset < 0 { offset += cycleWidth }
        needsDisplay = true
    }

    func index(at point: CGPoint) -> Int? {
        guard contains(point) else { return nil }
        let x = point.x / magnification + offset
        let column = Int(x / Self.stride)
        let center = (CGFloat(column) + 0.5) * Self.stride
        guard abs(x - center) < Self.footprint * 0.5 else { return nil }
        return column % items.count
    }

    func contains(_ point: CGPoint) -> Bool {
        bounds.insetBy(dx: 0, dy: 5 * magnification).contains(point)
    }

    func image(for kind: Ornament) -> NSImage? {
        if let cached = images[kind] { return cached }
        let image = Art.image(kind.rawValue)
        images[kind] = image
        return image
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.saveGState()
        defer { context.restoreGState() }
        context.scaleBy(x: magnification, y: magnification)
        context.clip(to: CGRect(x: 0, y: 0, width: drawingWidth, height: Self.height))

        let begin = Int(offset / Self.stride)
        let end = begin + Int(drawingWidth / Self.stride) + 2
        for column in max(0, begin - 1)...end {
            let index = column % items.count
            let center = (CGFloat(column) + 0.5) * Self.stride - offset
            let size = Self.footprint * (index == hovering ? 1.10 : 1)
            let rect = CGRect(x: center - size / 2, y: (Self.height - size) / 2,
                              width: size, height: size)
            let edgeDistance = min(center + 15, drawingWidth - center + 15)
            let opacity = max(0, min(1, edgeDistance / 35))
            if opacity > 0 {
                image(for: items[index])?.draw(in: rect, from: .zero, operation: .sourceOver, fraction: opacity)
            }
        }
    }
}
