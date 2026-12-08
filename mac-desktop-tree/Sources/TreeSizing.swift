import AppKit

enum TreeSizing {
    static let defaultPercent = 100.0
    static let range = 45.0...180.0

    static func validPercent(_ value: Double?) -> Double {
        guard let value, value.isFinite else { return defaultPercent }
        return min(range.upperBound, max(range.lowerBound, value))
    }
}

struct TreeLayout {
    let anchor: CGPoint
    let scene: CGRect
    let uiScale: CGFloat
    let sceneScale: CGFloat
    let trayAbove: Bool
    private let display: CGRect

    init(anchor desired: CGPoint, display: CGRect, percent: Double, hoverHeight: CGFloat) {
        self.display = display
        uiScale = min(1, display.height / 542, display.width / 463)
        let margin = 8 * uiScale
        let controls = hoverHeight * uiScale
        let fit = min(display.width / 424, (display.height - controls - margin * 2) / 410)
        sceneScale = min(uiScale * TreeSizing.validPercent(percent) / 100, fit)
        let width = 424 * sceneScale
        let height = 410 * sceneScale
        let safeX = 152 * sceneScale
        anchor = CGPoint(x: min(max(desired.x, display.minX + safeX), display.maxX - safeX),
                         y: min(max(desired.y, display.minY - 11 * sceneScale),
                                display.maxY - height + 7 * sceneScale))
        scene = CGRect(x: anchor.x - width / 2, y: anchor.y, width: width, height: height)
        let roomAbove = display.maxY - scene.maxY
        let roomBelow = scene.minY - display.minY
        trayAbove = roomAbove >= controls + margin || (roomBelow < controls + margin && roomAbove >= roomBelow)
    }

    func ribbon(above: Bool, trayHeight: CGFloat, actionsHeight: CGFloat) -> (tray: CGRect, actions: CGRect) {
        let width = 426 * uiScale
        let tray = trayHeight * uiScale
        let buttons = actionsHeight * uiScale
        let height = tray + buttons
        let margin = 8 * uiScale
        let x = min(max(anchor.x - width / 2, display.minX + margin), display.maxX - width - margin)
        let preferredY = above ? scene.maxY - 3 * uiScale : scene.minY - height + 3 * uiScale
        let y = min(max(preferredY, display.minY + margin), display.maxY - margin - height)
        return (CGRect(x: x, y: above ? y : y + buttons, width: width, height: tray),
                CGRect(x: x, y: above ? y + tray : y, width: width, height: buttons))
    }
}

final class TreeSizePanel: NSPanel {
    static let panelSize = CGSize(width: 320, height: 155)
    private let slider = NSSlider(value: TreeSizing.defaultPercent, minValue: TreeSizing.range.lowerBound,
                                  maxValue: TreeSizing.range.upperBound, target: nil, action: nil)
    private let value = NSTextField(labelWithString: "")
    private let onChange: (Double) -> Double

    init(onChange: @escaping (Double) -> Double) {
        self.onChange = onChange
        super.init(contentRect: CGRect(origin: .zero, size: Self.panelSize),
                   styleMask: [.titled, .closable, .utilityWindow], backing: .buffered, defer: false)
        title = "트리 크기"
        appearance = NSAppearance(named: .darkAqua)
        isFloatingPanel = true
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        let view = NSView(frame: CGRect(origin: .zero, size: Self.panelSize))
        contentView = view

        value.font = .monospacedDigitSystemFont(ofSize: 25, weight: .semibold)
        value.textColor = color(0xF8E7C5)
        value.frame = CGRect(x: 22, y: 104, width: 276, height: 31)
        view.addSubview(value)

        slider.frame = CGRect(x: 21, y: 69, width: 278, height: 27)
        slider.setAccessibilityLabel("트리 크기")
        slider.isContinuous = true
        slider.target = self
        slider.action = #selector(sliderChanged(_:))
        view.addSubview(slider)

        for (text, x, alignment): (String, CGFloat, NSTextAlignment) in [("45%", 23, .left), ("180%", 256, .right)] {
            let label = NSTextField(labelWithString: text)
            label.frame = CGRect(x: x, y: 51, width: 41, height: 18)
            label.textColor = .secondaryLabelColor
            label.alignment = alignment
            view.addSubview(label)
        }

        let reset = NSButton(title: "100%로 되돌리기", target: self, action: #selector(resetSize))
        reset.bezelStyle = .rounded
        reset.frame = CGRect(x: 22, y: 15, width: 133, height: 27)
        view.addSubview(reset)
    }

    func present(at position: CGPoint, requested: Double, applied: Double) {
        slider.doubleValue = requested
        updateLabel(requested: requested, applied: applied)
        if !isVisible { setFrameOrigin(position) }
        makeKeyAndOrderFront(nil)
    }

    @objc private func sliderChanged(_ sender: NSSlider) {
        let requested = sender.doubleValue.rounded()
        updateLabel(requested: requested, applied: onChange(requested))
    }

    @objc private func resetSize() {
        let requested = TreeSizing.defaultPercent
        slider.doubleValue = requested
        updateLabel(requested: requested, applied: onChange(requested))
    }

    private func updateLabel(requested: Double, applied: Double) {
        let percent = "\(Int(requested.rounded()))%"
        if applied < requested - 0.5 {
            let text = NSMutableAttributedString(string: percent, attributes: [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 25, weight: .semibold),
                .foregroundColor: color(0xF8E7C5)
            ])
            text.append(NSAttributedString(string: "   화면에 맞춤", attributes: [
                .font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor
            ]))
            value.attributedStringValue = text
        } else {
            value.stringValue = percent
        }
    }
}
