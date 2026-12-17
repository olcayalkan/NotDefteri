import Foundation

/// Diskteki metnin bilinen sürümle karşılaştırması. Not köküne bağlı değildir.
package enum DiskDurumu: Equatable {
    case ayni
    case degisti(String)
    case yok
    case okunamadi(String)

    package static func bak(_ url: URL, sonBilinen: String) -> DiskDurumu {
        guard FileManager.default.fileExists(atPath: url.path) else { return .yok }
        do {
            let disk = try String(contentsOf: url, encoding: .utf8)
            // Bayt karşılaştırması: String ==, NFC/NFD farkını gizler.
            return disk.utf8.elementsEqual(sonBilinen.utf8) ? .ayni : .degisti(disk)
        } catch {
            return .okunamadi(error.localizedDescription)
        }
    }
}
