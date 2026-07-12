import AppKit
import Foundation

/// Watches for Kobo eReaders appearing/disappearing as USB mass-storage
/// volumes. A volume counts as a Kobo when it carries `.kobo/KoboReader.sqlite`
/// (more reliable than matching the "KOBOeReader" volume name across models).
final class VolumeWatcher {

    /// Called on the main queue with the mounted Kobo volume URL, or nil.
    var onDeviceChange: ((URL?) -> Void)?

    private var observers: [NSObjectProtocol] = []

    func start() {
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) {
                [weak self] _ in
                self?.refresh()
            })
        }
        refresh()
    }

    func refresh() {
        onDeviceChange?(Self.findKoboVolume())
    }

    static func findKoboVolume() -> URL? {
        let volumes = FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: [.volumeNameKey],
            options: [.skipHiddenVolumes]) ?? []
        return volumes.first { KoboDatabase.findDatabase(onVolume: $0) != nil }
    }

    deinit {
        let center = NSWorkspace.shared.notificationCenter
        observers.forEach(center.removeObserver(_:))
    }
}
