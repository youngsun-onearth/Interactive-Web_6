import AppKit

if CommandLine.arguments.count == 3, CommandLine.arguments[1] == "--build-assets" {
    do {
        try Art.makeAssets(at: URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true))
    } catch {
        fputs("Artwork generation failed: \(error)\n", stderr)
        exit(EXIT_FAILURE)
    }
} else {
    let identifier = Bundle.main.bundleIdentifier ?? "com.interactiveweb.desktop-tree"
    guard let instance = SingleInstance(identifier: identifier) else { exit(EXIT_SUCCESS) }
    let application = NSApplication.shared
    application.setActivationPolicy(.accessory)
    let delegate = TreeApplication()
    application.delegate = delegate
    withExtendedLifetime((delegate, instance)) {
        application.run()
    }
}
