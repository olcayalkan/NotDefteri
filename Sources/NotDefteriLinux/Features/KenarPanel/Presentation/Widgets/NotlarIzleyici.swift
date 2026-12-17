import CGtk
import Foundation
import NotDefteriCekirdek

/// Sinyal verisini destroy notify ile bırakır; closure `self`e zayıf bağlıdır.
private final class IzleyiciTutucu {
    let calistir: (gpointer?, gpointer?, GFileMonitorEvent) -> Void
    init(_ calistir: @escaping (gpointer?, gpointer?, GFileMonitorEvent) -> Void) { self.calistir = calistir }
}

private func izleyiciTutucuyuBirak(_ veri: gpointer?, _ closure: UnsafeMutablePointer<GClosure>?) {
    guard let veri else { return }
    Unmanaged<AnyObject>.fromOpaque(veri).release()
}

/// GFileMonitor::changed (monitor, file, other_file, event_type).
private let izlemeC: @convention(c) (gpointer?, gpointer?, gpointer?, GFileMonitorEvent, gpointer?) -> Void = {
    _, dosya, diger, tur, veri in
    guard let veri else { return }
    Unmanaged<IzleyiciTutucu>.fromOpaque(veri).takeUnretainedValue().calistir(dosya, diger, tur)
}

/// GFileMonitor özyinelemeli değildir; klasör başına bir izleyici tutar.
final class NotlarIzleyici {
    private let olay: (Set<String>) -> Void
    private(set) var eksik = false
    private var izleyiciler: [String: UnsafeMutableRawPointer] = [:]
    private var bekleyenYollar = Set<String>()
    private var zamanlayiciIptal: ZamanlayiciIptal?

    init(olay: @escaping (Set<String>) -> Void) {
        self.olay = olay
    }

    deinit {
        zamanlayiciIptal?()
        for monitor in izleyiciler.values {
            g_file_monitor_cancel(UnsafeMutableRawPointer(monitor).assumingMemoryBound(to: GFileMonitor.self))
            g_object_unref(monitor)
        }
    }

    /// İstenen kümeyle eşitler; en az bir yeni izleyici kurulduysa true döner.
    @discardableResult
    func izle(_ klasorler: [String]) -> Bool {
        // inotify sınırı; gerisi odak dönüşündeki taramayla görülür.
        eksik = klasorler.count > 4000
        let istenen = Array(klasorler.prefix(4000))
        let istenenKume = Set(istenen)
        for yol in izleyiciler.keys.filter({ !istenenKume.contains($0) }) {
            birak(yol)
        }
        var yeniKuruldu = false
        for yol in istenen where izleyiciler[yol] == nil {
            let dosya = g_file_new_for_path(yol)
            var hata: UnsafeMutablePointer<GError>?
            let monitor = g_file_monitor_directory(dosya, GFileMonitorFlags(rawValue: 0), nil, &hata)
            g_object_unref(UnsafeMutableRawPointer(dosya))
            guard let monitor else {
                if let hata { g_error_free(hata) }
                // İlk başarısızlıkta çık; her taramada yığınla deneme yapılmasın.
                eksik = true
                break
            }
            if let hata { g_error_free(hata) }
            let hamMonitor = UnsafeMutableRawPointer(monitor)
            izleyiciler[yol] = hamMonitor
            let tutucu = IzleyiciTutucu { [weak self] dosya, diger, tur in
                self?.olayGeldi(dosya: dosya, diger: diger, tur: tur)
            }
            g_signal_connect_data(hamMonitor, "changed", unsafeBitCast(izlemeC, to: GCallback.self),
                                  Unmanaged.passRetained(tutucu).toOpaque(), izleyiciTutucuyuBirak,
                                  GConnectFlags(rawValue: 0))
            yeniKuruldu = true
        }
        return yeniKuruldu
    }

    private func birak(_ yol: String) {
        guard let monitor = izleyiciler.removeValue(forKey: yol) else { return }
        g_file_monitor_cancel(UnsafeMutableRawPointer(monitor).assumingMemoryBound(to: GFileMonitor.self))
        g_object_unref(monitor)
    }

    private func olayGeldi(dosya: gpointer?, diger: gpointer?, tur: GFileMonitorEvent) {
        // CHANGES_DONE_HINT ve ATTRIBUTE_CHANGED, CHANGED/CREATED/DELETED ile zaten yakalanır.
        if tur == G_FILE_MONITOR_EVENT_ATTRIBUTE_CHANGED || tur == G_FILE_MONITOR_EVENT_CHANGES_DONE_HINT { return }
        var yollar = Set<String>()
        if let yol = yolunuAl(dosya) { yollar.insert(yol) }
        if let yol = yolunuAl(diger) { yollar.insert(yol) }
        guard !yollar.isEmpty else { return }
        if tur == G_FILE_MONITOR_EVENT_CREATED {
            // Silinip yeniden kurulan klasörün eski izleyicisi ölüdür; sonraki izle yeniden kurar.
            for yol in yollar where izleyiciler[yol] != nil {
                for anahtar in izleyiciler.keys.filter({ $0 == yol || $0.hasPrefix(yol + "/") }) {
                    birak(anahtar)
                }
            }
        }
        bekleyenYollar.formUnion(yollar)
        // Zamanlayıcı sonraki olaylarla uzatılmaz: sürekli yazan bir eşitleme yenilemeyi ertelemesin.
        guard zamanlayiciIptal == nil else { return }
        zamanlayiciIptal = Platform.zamanlayici(0.4) { [weak self] in
            guard let self else { return }
            self.zamanlayiciIptal = nil
            let gonderilecek = self.bekleyenYollar
            self.bekleyenYollar.removeAll()
            if !gonderilecek.isEmpty { self.olay(gonderilecek) }
        }
    }

    private func yolunuAl(_ dosya: gpointer?) -> String? {
        guard let dosya, let yol = g_file_get_path(OpaquePointer(dosya)) else { return nil }
        defer { g_free(yol) }
        return String(cString: yol)
    }
}
