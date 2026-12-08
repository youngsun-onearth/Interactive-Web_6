import AppKit
import SceneKit
import UniformTypeIdentifiers

struct FileShortcut: Codable, Equatable {
    private enum Kind: String, Codable {
        case app, folder, file

        var uniformType: UTType {
            switch self {
            case .app: return .applicationBundle
            case .folder: return .folder
            case .file: return .data
            }
        }

        var enamel: (UInt32, UInt32) {
            switch self {
            case .app: return (0x4F2946, 0x241828)
            case .folder: return (0x205C58, 0x173A35)
            case .file: return (0x35496C, 0x222C45)
            }
        }
    }

    let savedName: String
    private let path: String
    private let bookmark: Data?
    private let kind: Kind

    static func fileURLs(from pasteboard: NSPasteboard) -> [URL] {
        pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true])
            as? [URL] ?? []
    }

    init?(url: URL) {
        guard url.isFileURL, url.host == nil || url.host == "" || url.host == "localhost" else { return nil }
        let url = url.standardizedFileURL
        guard let values = try? url.resourceValues(forKeys: [.localizedNameKey, .isApplicationKey, .isDirectoryKey]),
              (try? url.checkResourceIsReachable()) == true else { return nil }
        savedName = values.localizedName ?? FileManager.default.displayName(atPath: url.path)
        path = url.path
        bookmark = try? url.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil)
        kind = values.isApplication == true ? .app : (values.isDirectory == true ? .folder : .file)
    }

    func destination() -> URL? {
        if let bookmark {
            var stale = false
            if let located = try? URL(resolvingBookmarkData: bookmark, options: [.withoutUI, .withoutMounting],
                                      relativeTo: nil, bookmarkDataIsStale: &stale),
               located.isFileURL, (try? located.checkResourceIsReachable()) == true {
                return located
            }
        }
        let original = URL(fileURLWithPath: path)
        return (try? original.checkResourceIsReachable()) == true ? original : nil
    }

    func artwork() -> ShortcutArtwork {
        let location = destination()
        let workspace = NSWorkspace.shared
        let icon = location.map { workspace.icon(forFile: $0.path) } ?? workspace.icon(for: kind.uniformType)
        let currentName = location.flatMap { try? $0.resourceValues(forKeys: [.localizedNameKey]).localizedName }
        return ShortcutArtwork(name: currentName ?? savedName, icon: icon, enamel: kind.enamel)
    }
}

struct ShortcutArtwork {
    let name: String
    let face: NSImage

    init(name: String, icon: NSImage, enamel: (UInt32, UInt32)) {
        self.name = name
        face = NSImage(size: CGSize(width: 300, height: 282), flipped: false) { rect in
            let plaque = NSBezierPath(roundedRect: rect, xRadius: 31, yRadius: 31)
            NSGradient(starting: color(enamel.0), ending: color(enamel.1))?.draw(in: plaque, angle: -69)
            let inset = NSBezierPath(roundedRect: rect.insetBy(dx: 9, dy: 9), xRadius: 24, yRadius: 24)
            color(0xF6D394, alpha: 0.80).setStroke()
            inset.lineWidth = 3
            inset.stroke()

            let setting = NSBezierPath(ovalIn: CGRect(x: 68, y: 74, width: 164, height: 164))
            NSGradient(starting: color(0xFFF6DA, alpha: 0.20),
                       ending: color(0xFCDBA2, alpha: 0.07))?.draw(in: setting, angle: -54)
            color(0xEDCD98, alpha: 0.63).setStroke()
            setting.lineWidth = 2
            setting.stroke()
            icon.draw(in: CGRect(x: 80, y: 85, width: 140, height: 140),
                      from: .zero, operation: .sourceOver, fraction: 1,
                      respectFlipped: true, hints: [.interpolation: NSImageInterpolation.high])

            sparkle(at: CGPoint(x: 44, y: 209), radius: 12, tint: color(0xFBE2A6, alpha: 0.86))
            sparkle(at: CGPoint(x: 254, y: 114), radius: 9, tint: color(0xFBE2A6, alpha: 0.74))

            let label = CGRect(x: 16, y: 16, width: 268, height: 58)
            let insetLabel = NSBezierPath(roundedRect: label, xRadius: 14, yRadius: 14)
            color(0x100F18, alpha: 0.50).setFill()
            insetLabel.fill()
            let style = NSMutableParagraphStyle()
            style.alignment = .center
            style.lineBreakMode = .byTruncatingMiddle
            NSAttributedString(string: name, attributes: [
                .font: NSFont.systemFont(ofSize: 48, weight: .bold), .foregroundColor: color(0xFFF6E6),
                .paragraphStyle: style
            ]).draw(in: CGRect(x: 20, y: 14, width: 260, height: 58))
            return true
        }
    }

    func model() -> SCNNode {
        let node = SCNNode()
        box(node, V3(0.688, 0.656, 0.085), Paint.gold, bevel: 0.045)
        let enamel = SCNMaterial()
        enamel.lightingModel = .constant
        enamel.diffuse.contents = face
        for sign: Float in [-1, 1] {
            let plaque = SCNPlane(width: 0.660, height: 0.622)
            plaque.cornerRadius = 0.050
            let side = part(node, plaque, enamel, V3(0, 0, sign * 0.044))
            if sign < 0 { side.simdEulerAngles.y = .pi }
        }
        part(node, SCNCylinder(radius: 0.048, height: 0.040), Paint.paleGold, V3(0, 0.335, 0))
        return node
    }
}
