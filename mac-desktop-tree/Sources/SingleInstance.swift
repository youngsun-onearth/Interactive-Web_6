import Foundation
import Darwin

final class SingleInstance {
    private let descriptor: Int32

    init?(identifier: String, directory: URL? = nil) {
        let files = FileManager.default
        guard let root = directory ?? files.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        let folder = root.appendingPathComponent(identifier, isDirectory: true)
        do {
            try files.createDirectory(at: folder, withIntermediateDirectories: true)
        } catch {
            NSLog("Could not create instance lock directory: %@", error.localizedDescription)
            return nil
        }
        let file = folder.appendingPathComponent("running.lock")
        let descriptor = open(file.path, O_CREAT | O_RDWR | O_CLOEXEC | O_NOFOLLOW, 0o600)
        guard descriptor >= 0 else {
            NSLog("Could not open the instance lock: %d", errno)
            return nil
        }
        guard flock(descriptor, LOCK_EX | LOCK_NB) == 0 else {
            close(descriptor)
            return nil
        }
        self.descriptor = descriptor
    }

    deinit { close(descriptor) }
}
