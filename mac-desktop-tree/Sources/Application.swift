import AppKit
import ServiceManagement

private enum PanelPage {
    case welcome
    case login
    case help
}

final class TreeApplication: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem?
    private var tree: DesktopTree?
    private var panel: NSWindow?
    private var sizePanel: TreeSizePanel?
    private var page: PanelPage = .welcome
    private var visibilityItem: NSMenuItem?
    private var loginItem: NSMenuItem?
    private let loginService = SMAppService.mainApp

    private static let welcomeKey = "completed-desktop-tree-welcome"

    func applicationDidFinishLaunching(_ notification: Notification) {
        makeStatusMenu()
        let tree = DesktopTree()
        self.tree = tree
        tree.onSizeSettings = { [weak self] in self?.sizeSettings() }
        tree.show()
        if !UserDefaults.standard.bool(forKey: Self.welcomeKey) {
            show(.welcome)
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if statusItem == nil { makeStatusMenu() }
        statusItem?.isVisible = true
        tree?.show()
        if let panel {
            panel.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        }
        return true
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        if page == .login, panel != nil { refreshPanel() }
    }

    func applicationWillTerminate(_ notification: Notification) { tree?.save() }

    func windowWillClose(_ notification: Notification) {
        guard let closing = notification.object as? NSWindow, closing === panel else { return }
        if page == .welcome { UserDefaults.standard.set(true, forKey: Self.welcomeKey) }
        panel = nil
    }

    private func makeStatusMenu() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.autosaveName = "Desktop Tree"
        statusItem = item

        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        visibilityItem = add("트리 숨기기", action: #selector(toggleTree), to: menu)
        loginItem = add("로그인 시 자동 실행…", action: #selector(loginSettings), to: menu)
        add("사용 방법…", action: #selector(help), to: menu)
        add("트리 크기…", action: #selector(sizeSettings), to: menu)
        add("트리 위치 되돌리기", action: #selector(resetTree), to: menu)
        menu.addItem(.separator())
        let quit = add("바탕화면 트리 종료", action: #selector(quitApp), to: menu)
        quit.keyEquivalent = "q"
        item.menu = menu
        if let button = item.button {
            button.setAccessibilityLabel("바탕화면 트리")
            button.toolTip = "바탕화면 트리"
            if let image = NSImage(systemSymbolName: "tree.fill", accessibilityDescription: "바탕화면 트리")
                ?? NSImage(systemSymbolName: "sparkle", accessibilityDescription: "바탕화면 트리") {
                image.isTemplate = true
                button.image = image.withSymbolConfiguration(.init(pointSize: 15, weight: .medium)) ?? image
                button.imagePosition = .imageOnly
            } else {
                button.title = "🎄"
            }
        }
        item.isVisible = true

    }

    @discardableResult
    private func add(_ title: String, action: Selector, to menu: NSMenu) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        menu.addItem(item)
        return item
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        visibilityItem?.title = tree?.isVisible == true ? "트리 숨기기" : "트리 표시하기"
        loginItem?.state = loginService.status == .enabled ? .on : .off
    }

    @objc private func toggleTree() {
        guard let tree else { return }
        if tree.isVisible { tree.hide() } else { tree.show() }
    }

    @objc private func resetTree() {
        tree?.resetPosition()
        tree?.show()
    }

    @objc private func sizeSettings() {
        guard let tree else { return }
        tree.show()
        let panel = sizePanel ?? TreeSizePanel { [weak tree] size in tree?.resize(to: size) ?? size }
        sizePanel = panel
        let origin = tree.sizePanelOrigin(for: TreeSizePanel.panelSize)
        NSApp.activate(ignoringOtherApps: true)
        panel.present(at: origin, requested: tree.sizePercent, applied: tree.appliedSizePercent)
    }

    @objc private func loginSettings() { show(.login) }
    @objc private func help() { show(.help) }
    @objc private func quitApp() { NSApp.terminate(nil) }

    private func show(_ page: PanelPage) {
        self.page = page
        if panel == nil {
            let panel = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 620, height: 356),
                                 styleMask: [.titled, .closable, .fullSizeContentView],
                                 backing: .buffered, defer: false)
            panel.title = "바탕화면 트리"
            panel.titleVisibility = .hidden
            panel.titlebarAppearsTransparent = true
            panel.backgroundColor = color(0x152C29)
            panel.appearance = NSAppearance(named: .darkAqua)
            panel.isReleasedWhenClosed = false
            panel.isMovableByWindowBackground = true
            panel.delegate = self
            panel.center()
            self.panel = panel
        }
        refreshPanel()
        panel?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func refreshPanel() {
        guard let panel else { return }
        let view = PanelArtwork(frame: CGRect(x: 0, y: 0, width: 620, height: 356))
        panel.contentView = view

        switch page {
        case .welcome:
            view.heading("바탕화면 트리", subtitle: "로그인할 때 트리를 열까요?")
            view.copy("Mac에 로그인하면 꾸며 둔 트리가\n마지막 위치에 자동으로 나타납니다.\n메뉴 막대의 트리 아이콘에서 언제든 바꿀 수 있어요.", top: 181)
            view.button("로그인할 때 열기", at: 34, width: 146, accent: true,
                        action: #selector(confirmWelcome), target: self)
            view.button("나중에", at: 190, width: 90, action: #selector(closePanel), target: self)
        case .login:
            view.heading("자동 실행", subtitle: "로그인 시 자동 실행")
            switch loginService.status {
            case .enabled:
                view.copy("자동 실행이 켜져 있습니다.\n다음 로그인부터 바탕화면에 트리가 나타납니다.", top: 181)
                view.button("자동 실행 끄기", at: 34, width: 143, accent: true,
                            action: #selector(changeLogin), target: self)
            case .requiresApproval:
                view.copy("시스템 설정에서 ‘바탕화면 트리’를 허용하면\n다음 로그인부터 트리가 자동으로 열립니다.", top: 181)
                view.button("시스템 설정 열기", at: 34, width: 150, accent: true,
                            action: #selector(openSystemLogin), target: self)
                view.button("등록 취소", at: 194, width: 95, action: #selector(changeLogin), target: self)
            default:
                view.copy("자동 실행이 꺼져 있습니다.\n켜면 Mac에 로그인할 때 트리가 자동으로 열립니다.", top: 181)
                view.button("자동 실행 켜기", at: 34, width: 143, accent: true,
                            action: #selector(changeLogin), target: self)
            }
        case .help:
            view.heading("트리 꾸미기", subtitle: "바탕화면에서 바로 조작하세요")
            view.copy("포인터를 올리면 오너먼트 목록이 열립니다.\n장식을 트리에 끌어 놓고, 다시 끌어 옮길 수 있어요.\n트리 위에서 위아래로 스크롤하면 좌우로 회전해요.\n가지를 끌면 트리가 움직이고, 우클릭하면 장식을 지워요.", top: 181)
            view.button("닫기", at: 34, width: 97, accent: true, action: #selector(closePanel), target: self)
        }
    }

    @objc private func confirmWelcome() {
        UserDefaults.standard.set(true, forKey: Self.welcomeKey)
        if loginService.status == .enabled {
            closePanel()
            return
        }
        adjustLogin(enable: true, fromWelcome: true)
    }

    @objc private func changeLogin() {
        let status = loginService.status
        adjustLogin(enable: status != .enabled && status != .requiresApproval)
    }

    private func adjustLogin(enable: Bool, fromWelcome: Bool = false) {
        guard let panel else { return }
        var errorMessage: String?
        do {
            if enable {
                if loginService.status != .requiresApproval { try loginService.register() }
            } else {
                try loginService.unregister()
            }
        } catch {
            if !(enable && (loginService.status == .enabled || loginService.status == .requiresApproval)) {
                errorMessage = error.localizedDescription
            }
        }
        if enable && loginService.status == .enabled && fromWelcome {
            closePanel()
            return
        }
        page = .login
        refreshPanel()
        if let errorMessage {
            let alert = NSAlert()
            alert.messageText = "자동 실행을 변경할 수 없어요"
            alert.informativeText = "앱을 응용 프로그램 폴더에 복사해 연 뒤 다시 시도해 주세요.\n\n\(errorMessage)"
            alert.addButton(withTitle: "확인")
            alert.beginSheetModal(for: panel)
        }
    }

    @objc private func openSystemLogin() { SMAppService.openSystemSettingsLoginItems() }
    @objc private func closePanel() { panel?.close() }
}

private final class PanelArtwork: NSView {
    private let tree = Art.image("tree")

    override func draw(_ dirtyRect: NSRect) {
        let gradient = NSGradient(starting: color(0x244238), ending: color(0x101E21))
        gradient?.draw(in: bounds, angle: -38)
        let frame = CGRect(x: 358, y: 25, width: 239, height: 304)
        let glass = NSBezierPath(roundedRect: frame, xRadius: 20, yRadius: 20)
        NSGradient(starting: color(0x315747), ending: color(0x162D2C))?.draw(in: glass, angle: -71)
        color(0x789382, alpha: 0.56).setStroke()
        glass.stroke()

        NSGraphicsContext.saveGraphicsState()
        glass.addClip()
        let aura = NSBezierPath(ovalIn: CGRect(x: 363, y: 39, width: 225, height: 268))
        NSGradient(colorsAndLocations: (color(0x82B69A, alpha: 0.30), 0), (.clear, 0.89))?
            .draw(in: aura, relativeCenterPosition: CGPoint(x: 0.10, y: 0.08))
        for index in 0..<36 {
            let x = CGFloat(index * 53 % 217) + 371
            let y = CGFloat(index * 97 % 272) + 44
            let radius = [0.5, 0.9, 1.3, 0.7][index % 4]
            let fleck = NSBezierPath(ovalIn: CGRect(x: x, y: y, width: radius * 2, height: radius * 2))
            color(0xE1EAD3, alpha: index.isMultiple(of: 3) ? 0.58 : 0.27).setFill()
            fleck.fill()
        }
        sparkle(at: CGPoint(x: 409, y: 254), radius: 7.5, tint: color(0xFFDF9F, alpha: 0.85))
        sparkle(at: CGPoint(x: 548, y: 274), radius: 5.5, tint: color(0xFFDF9F, alpha: 0.77))
        sparkle(at: CGPoint(x: 558, y: 147), radius: 6, tint: color(0xFFDF9F, alpha: 0.68))
        tree?.draw(in: CGRect(x: 355, y: 37, width: 245, height: 281),
                   from: .zero, operation: .sourceOver, fraction: 1)
        NSGraphicsContext.restoreGraphicsState()
    }

    func heading(_ title: String, subtitle: String) {
        addText(title, frame: CGRect(x: 34, y: 230, width: 310, height: 51),
                font: .systemFont(ofSize: 36, weight: .bold), tint: color(0xFFF2DC))
        addText(subtitle, frame: CGRect(x: 35, y: 193, width: 310, height: 28),
                font: .systemFont(ofSize: 16, weight: .semibold), tint: color(0xF3D39E))
    }

    func copy(_ text: String, top: CGFloat) {
        let style = NSMutableParagraphStyle()
        style.lineSpacing = 5
        let field = NSTextField(wrappingLabelWithString: text)
        field.attributedStringValue = NSAttributedString(string: text, attributes: [
            .font: NSFont.systemFont(ofSize: 13), .foregroundColor: color(0xCEE0D8), .paragraphStyle: style
        ])
        let fitted = field.sizeThatFits(NSSize(width: 310, height: 150))
        field.frame = CGRect(x: 35, y: top - fitted.height, width: 310, height: fitted.height)
        addSubview(field)
    }

    func button(_ title: String, at x: CGFloat, width: CGFloat, accent: Bool = false,
                action: Selector, target: AnyObject) {
        let button = NSButton(title: title, target: target, action: action)
        button.bezelStyle = .rounded
        button.controlSize = .large
        button.font = .systemFont(ofSize: 13, weight: .semibold)
        button.frame = CGRect(x: x, y: 48, width: width, height: 33)
        if accent {
            button.bezelColor = color(0xBD8B49)
            button.keyEquivalent = "\r"
        }
        addSubview(button)
    }

    private func addText(_ string: String, frame: CGRect, font: NSFont, tint: NSColor) {
        let field = NSTextField(labelWithString: string)
        field.font = font
        field.textColor = tint
        field.frame = frame
        addSubview(field)
    }
}
