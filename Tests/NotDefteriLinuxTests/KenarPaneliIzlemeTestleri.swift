import XCTest
import CGtk
import Foundation
import NotDefteriCekirdek
@testable import NotDefteriLinux

/// Dış değişiklikler pencere odağı değişmeden kenar paneline yansır; kendi yazımımız modeli kurmaz.
final class KenarPaneliIzlemeTestleri: XCTestCase {

    private func pompalama(_ sure: TimeInterval) {
        let son = Date().addingTimeInterval(sure)
        while Date() < son {
            while g_main_context_iteration(nil, 0) != 0 {}
            RunLoop.current.run(until: Date().addingTimeInterval(0.01))
        }
    }

    private func bekle(_ kosul: () -> Bool, sure: TimeInterval = 5) -> Bool {
        let son = Date().addingTimeInterval(sure)
        while Date() < son {
            while g_main_context_iteration(nil, 0) != 0 {}
            RunLoop.current.run(until: Date().addingTimeInterval(0.01))
            if kosul() { return true }
        }
        return kosul()
    }

    private func kurulum() throws -> (panel: LinuxKenarPaneli, kok: URL, pencere: LinuxPencere, temizle: () -> Void) {
        try XCTSkipUnless(GrafikTestOrtami.hazir, "GTK grafik ekranı yok.")
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NOTDEFTERI_KOK"]?.hasPrefix("/tmp/") == true,
                          "Bütünleşme testi sentetik NOTDEFTERI_KOK gerektirir.")
        let kimlik = "org.notdefteri.KenarIzleme.t" + UUID().uuidString.replacingOccurrences(of: "-", with: "")
        let uygulama = try XCTUnwrap(gtk_application_new(kimlik, GApplicationFlags(rawValue: 1 << 5)))
        XCTAssertNotEqual(g_application_register(UnsafeMutableRawPointer(uygulama).assumingMemoryBound(to: GApplication.self), nil, nil), 0)
        let pencere = LinuxPencere(uygulama: uygulama)
        let editor = LinuxEditor(pencere: pencere)
        pencere.editor = editor
        LinuxBlokMenusu.kur(pencere: pencere, editor: editor)
        LinuxGorseller.kur(pencere: pencere, editor: editor)
        LinuxTablolar.kur(editor: editor)
        LinuxKodVeUyari.kur(pencere: pencere, editor: editor)
        LinuxKatlama.kur(pencere: pencere, editor: editor)
        let panel = LinuxKenarPaneli(pencere: pencere)
        pencere.kenarPaneli = panel
        XCTAssertTrue(bekle { panel.modelKurulumSayisi >= 1 }, "ilk ağaç taraması gelmedi")
        gtk_window_present(nd_window(pencere.pencere))
        pompalama(0.2)
        let temizle: () -> Void = {
            gtk_window_destroy(nd_window(pencere.pencere))
            g_object_unref(UnsafeMutableRawPointer(uygulama))
        }
        return (panel, notlarKlasoru(), pencere, temizle)
    }

    private func sayfaOlustur(_ kok: URL, _ yol: String, metin: String = "# Sayfa\n") throws -> URL {
        let klasor = kok.appendingPathComponent(yol, isDirectory: true)
        try FileManager.default.createDirectory(at: klasor, withIntermediateDirectories: true)
        let url = klasor.appendingPathComponent("index.md")
        try metin.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    /// Panel ağaç listesini widget ağacında bulur.
    private func listeBul(_ widget: UnsafeMutablePointer<GtkWidget>) -> UnsafeMutablePointer<GtkWidget>? {
        if g_type_check_instance_is_a(UnsafeMutableRawPointer(widget).assumingMemoryBound(to: GTypeInstance.self),
                                      gtk_list_view_get_type()) != 0 { return widget }
        var cocuk = gtk_widget_get_first_child(widget)
        while let mevcut = cocuk {
            if let bulunan = listeBul(mevcut) { return bulunan }
            cocuk = gtk_widget_get_next_sibling(mevcut)
        }
        return nil
    }

    /// Dal satırını bulur; satır +1 referansla döner, çağıran bırakır.
    private func dalSatiri(_ pencere: LinuxPencere, _ yol: String) -> OpaquePointer? {
        guard let liste = listeBul(pencere.kenarPanelYuvasi),
              let model = gtk_list_view_get_model(OpaquePointer(UnsafeMutableRawPointer(liste))) else { return nil }
        for sira in 0..<g_list_model_get_n_items(model) {
            guard let hamSatir = g_list_model_get_item(model, sira) else { continue }
            let satir = OpaquePointer(hamSatir)
            guard let oge = gtk_tree_list_row_get_item(satir) else { g_object_unref(hamSatir); continue }
            let metin = gtk_string_object_get_string(OpaquePointer(oge)).map { String(cString: $0) }
            g_object_unref(oge)
            if metin == yol { return satir }
            g_object_unref(hamSatir)
        }
        return nil
    }

    /// Dal satırının genişleme durumu; satır yoksa nil.
    private func dalAcikMi(_ pencere: LinuxPencere, _ yol: String) -> Bool? {
        guard let satir = dalSatiri(pencere, yol) else { return nil }
        defer { g_object_unref(UnsafeMutableRawPointer(satir)) }
        return gtk_tree_list_row_get_expanded(satir) != 0
    }

    func testDisaridanEklenenSayfaGorunur() throws {
        let (panel, kok, _, temizle) = try kurulum()
        defer { temizle() }
        try XCTSkipUnless(panel.canliIzlemeVar, "inotify sınırı dolu")
        let url = try sayfaOlustur(kok, "DisEkle-\(UUID().uuidString)")
        XCTAssertTrue(bekle { panel.tumNotUrlListesi.contains(url) }, "eklenen sayfa listede yok")
    }

    func testDisaridanSilinenSayfaKaldirilir() throws {
        let (panel, kok, _, temizle) = try kurulum()
        defer { temizle() }
        try XCTSkipUnless(panel.canliIzlemeVar, "inotify sınırı dolu")
        let url = try sayfaOlustur(kok, "DisSil-\(UUID().uuidString)")
        XCTAssertTrue(bekle { panel.tumNotUrlListesi.contains(url) })
        try FileManager.default.removeItem(at: url.deletingLastPathComponent())
        XCTAssertTrue(bekle { !panel.tumNotUrlListesi.contains(url) }, "silinen sayfa hâlâ listede")
    }

    func testDisaridanYenidenAdlandirilanSayfaGorunur() throws {
        let (panel, kok, _, temizle) = try kurulum()
        defer { temizle() }
        try XCTSkipUnless(panel.canliIzlemeVar, "inotify sınırı dolu")
        let kimlik = UUID().uuidString
        let eski = try sayfaOlustur(kok, "EskiAd-\(kimlik)")
        XCTAssertTrue(bekle { panel.tumNotUrlListesi.contains(eski) })
        let yeniKlasor = kok.appendingPathComponent("YeniAd-\(kimlik)", isDirectory: true)
        try FileManager.default.moveItem(at: eski.deletingLastPathComponent(), to: yeniKlasor)
        let yeni = yeniKlasor.appendingPathComponent("index.md")
        XCTAssertTrue(bekle { panel.tumNotUrlListesi.contains(yeni) && !panel.tumNotUrlListesi.contains(eski) },
                      "yeniden adlandırılan sayfa listede yok ya da eski adı duruyor")
    }

    func testSonradanAcilanKlasorunIcineEklenenAltSayfaGorunur() throws {
        let (panel, kok, _, temizle) = try kurulum()
        defer { temizle() }
        try XCTSkipUnless(panel.canliIzlemeVar, "inotify sınırı dolu")
        let kimlik = UUID().uuidString
        let ust = try sayfaOlustur(kok, "Ust-\(kimlik)")
        XCTAssertTrue(bekle { panel.tumNotUrlListesi.contains(ust) })
        // Üst klasörün izleyicisi listeye girdiği anda kurulmuştur; alt sayfa onunla görülmelidir.
        let alt = try sayfaOlustur(kok, "Ust-\(kimlik)/Alt-\(kimlik)")
        XCTAssertTrue(bekle { panel.tumNotUrlListesi.contains(alt) }, "alt sayfa listede yok")
    }

    func testGecmisVeAtomikYenidenYazimListeyiKurmaz() throws {
        let (panel, kok, _, temizle) = try kurulum()
        defer { temizle() }
        try XCTSkipUnless(panel.canliIzlemeVar, "inotify sınırı dolu")
        let url = try sayfaOlustur(kok, "Sessiz-\(UUID().uuidString)", metin: "# Ilk\n")
        XCTAssertTrue(bekle { panel.tumNotUrlListesi.contains(url) })
        pompalama(1)
        let once = panel.modelKurulumSayisi

        let gecmis = url.deletingLastPathComponent().appendingPathComponent(".gecmis", isDirectory: true)
        try FileManager.default.createDirectory(at: gecmis, withIntermediateDirectories: true)
        try "# gecmis\n".write(to: gecmis.appendingPathComponent("surum.md"), atomically: true, encoding: .utf8)
        pompalama(1.2)
        XCTAssertEqual(panel.modelKurulumSayisi, once, ".gecmis yazımı listeyi kurdu")

        try "# Ikinci\n".write(to: url, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.modificationDate: Date().addingTimeInterval(10)], ofItemAtPath: url.path)
        XCTAssertTrue(bekle { panel.icerikOnbellek[url]?.hamMarkdown == "# Ikinci\n" }, "yeni içerik önbelleğe gelmedi")
        pompalama(0.5)
        XCTAssertEqual(panel.modelKurulumSayisi, once, "atomik yeniden yazım listeyi kurdu")
        XCTAssertTrue(panel.tumNotUrlListesi.contains(url))
    }

    func testKokGeciciYenidenAdlandirilincaListeBosalmaz() throws {
        let (panel, kok, _, temizle) = try kurulum()
        defer { temizle() }
        let url = try sayfaOlustur(kok, "KokKoruma-\(UUID().uuidString)")
        // İzleyicisiz de çalışsın diye sessiz yenile.
        panel.sessizYenile()
        XCTAssertTrue(bekle { panel.tumNotUrlListesi.contains(url) })
        pompalama(0.5)

        let yedek = kok.deletingLastPathComponent()
            .appendingPathComponent("notlar-yedek-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.moveItem(at: kok, to: yedek)
        panel.sessizYenile()
        pompalama(2)
        let korundu = panel.tumNotUrlListesi.contains(url)
        // Kök geri konur; yokluğunda boş klasör yeniden kurulmuşsa önce o alınır.
        if FileManager.default.fileExists(atPath: kok.path) { try? FileManager.default.removeItem(at: kok) }
        try FileManager.default.moveItem(at: yedek, to: kok)
        XCTAssertTrue(korundu, "kök geçici yokken liste boşaldı")
        panel.sessizYenile()
        XCTAssertTrue(bekle { panel.tumNotUrlListesi.contains(url) })
    }

    func testSurekliSessizYenileYeniSayfayiGetirir() throws {
        let (panel, kok, _, temizle) = try kurulum()
        defer { temizle() }
        let url = try sayfaOlustur(kok, "Aclik-\(UUID().uuidString)")
        // Her turda sessiz yenileme süren taramayı geçersiz kılmamalı.
        let son = Date().addingTimeInterval(5)
        var geldi = false
        while Date() < son {
            while g_main_context_iteration(nil, 0) != 0 {}
            panel.sessizYenile()
            RunLoop.current.run(until: Date().addingTimeInterval(0.01))
            if panel.tumNotUrlListesi.contains(url) { geldi = true; break }
        }
        XCTAssertTrue(geldi, "sürekli sessiz yenilemede yeni sayfa gelmedi")
    }

    func testDisEklemelerSonrasiAcikDalKapanmaz() throws {
        let kok = notlarKlasoru()
        let kimlik = UUID().uuidString
        let dal = try sayfaOlustur(kok, "AA DAL-\(kimlik)")
        let alt = try sayfaOlustur(kok, "AA DAL-\(kimlik)/Alt-\(kimlik)")
        let dalYolu = dal.deletingLastPathComponent().path
        let eskiKayit = gAyarlar.stringArray(forKey: "acikKlasorler")
        gAyarlar.set(Array(Set(eskiKayit ?? []).union([dalYolu])), forKey: "acikKlasorler")
        defer {
            if let eskiKayit { gAyarlar.set(eskiKayit, forKey: "acikKlasorler") }
            else { gAyarlar.removeObject(forKey: "acikKlasorler") }
        }
        let (panel, _, pencere, temizle) = try kurulum()
        defer { temizle() }
        XCTAssertTrue(bekle { panel.tumNotUrlListesi.contains(alt) }, "alt sayfa listede yok")
        pompalama(0.5)
        XCTAssertTrue(dalAcikMi(pencere, dalYolu) == true, "dal başlangıçta açık değil")
        XCTAssertTrue((gAyarlar.stringArray(forKey: "acikKlasorler") ?? []).contains(dalYolu),
                      "dal başlangıçta kayıtta değil")
        for ad in ["B1", "B2"] {
            let url = try sayfaOlustur(kok, "\(ad)-\(kimlik)")
            panel.sessizYenile()
            XCTAssertTrue(bekle { panel.tumNotUrlListesi.contains(url) }, "\(ad) listede yok")
            pompalama(0.5)
            XCTAssertTrue(dalAcikMi(pencere, dalYolu) == true, "\(ad) eklenince dal kapandı")
            XCTAssertTrue((gAyarlar.stringArray(forKey: "acikKlasorler") ?? []).contains(dalYolu),
                          "\(ad) eklenince dal kayıttan silindi")
        }
    }

    func testDisDegisiklikAcikNotuYenilerBaskaNotYenilemez() throws {
        let (panel, kok, pencere, temizle) = try kurulum()
        defer { temizle() }
        try XCTSkipUnless(panel.canliIzlemeVar, "inotify sınırı dolu")
        let editor = try XCTUnwrap(pencere.editor)
        let kimlik = UUID().uuidString
        let acik = try sayfaOlustur(kok, "AcikNot-\(kimlik)", metin: "Acik ilk satir\n")
        let baska = try sayfaOlustur(kok, "BaskaNot-\(kimlik)", metin: "Baska ilk satir\n")
        XCTAssertTrue(bekle { panel.tumNotUrlListesi.contains(acik) && panel.tumNotUrlListesi.contains(baska) })
        pompalama(0.3)
        pencere.notSecildi(acik)
        XCTAssertTrue(bekle { editor.acikURL == acik }, "not açılmadı")
        XCTAssertTrue(bekle { editor.belge.string.contains("Acik ilk satir") })
        pompalama(0.3)
        let acilis = editor.yuklemeSayisi

        try "Acik dis satir\n".write(to: acik, atomically: true, encoding: .utf8)
        XCTAssertTrue(bekle { editor.yuklemeSayisi > acilis && editor.belge.string.contains("Acik dis satir") },
                      "açık not dış değişiklikle yenilenmedi")
        pompalama(0.5)
        let yenilendi = editor.yuklemeSayisi

        try "Baska dis satir\n".write(to: baska, atomically: true, encoding: .utf8)
        // Olayın işlendiği önbellekten anlaşılır; ondan sonra yükleme artmamalı.
        XCTAssertTrue(bekle { panel.icerikOnbellek[baska]?.hamMarkdown == "Baska dis satir\n" },
                      "başka notun değişikliği işlenmedi")
        pompalama(0.5)
        XCTAssertEqual(editor.yuklemeSayisi, yenilendi, "başka not değişince açık not yeniden yüklendi")
    }

    func testSilinipYenidenOlusturulanAcikNotYenilenir() throws {
        let (panel, kok, pencere, temizle) = try kurulum()
        defer { temizle() }
        try XCTSkipUnless(panel.canliIzlemeVar, "inotify sınırı dolu")
        let editor = try XCTUnwrap(pencere.editor)
        let kimlik = UUID().uuidString
        let acik = try sayfaOlustur(kok, "YenidenOlusan-\(kimlik)", metin: "Eski icerik\n")
        XCTAssertTrue(bekle { panel.tumNotUrlListesi.contains(acik) })
        pompalama(0.3)
        pencere.notSecildi(acik)
        XCTAssertTrue(bekle { editor.acikURL == acik }, "not açılmadı")
        XCTAssertTrue(bekle { editor.belge.string.contains("Eski icerik") })
        pompalama(0.3)
        let acilis = editor.yuklemeSayisi

        try FileManager.default.removeItem(at: acik)
        XCTAssertTrue(bekle { !panel.tumNotUrlListesi.contains(acik) }, "silinen not listeden düşmedi")
        // Yeniden oluşturma yapı olayı sayılır; yine de editör yenilenmeli.
        try "Yeni icerik\n".write(to: acik, atomically: true, encoding: .utf8)
        XCTAssertTrue(bekle { editor.yuklemeSayisi > acilis && editor.belge.string.contains("Yeni icerik") },
                      "yeniden oluşturulan açık not yenilenmedi")
    }
}
