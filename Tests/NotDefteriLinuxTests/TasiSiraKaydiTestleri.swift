import XCTest
import CGtk
import Foundation
import NotDefteriCekirdek
@testable import NotDefteriLinux

/// #67: Taşımada sıra kaydı yazılamazsa sayfa taşınmış olsa bile "Sıralanamadı" uyarısı çıkmalı;
/// yazılabiliyorsa uyarı çıkmamalı ve sıra dosyası doğru yazılmalı.
final class TasiSiraKaydiTestleri: XCTestCase {
    private func olaylariIsle() {
        for _ in 0..<3 {
            GrafikTestOrtami.glibDongusu()
            RunLoop.current.run(until: Date().addingTimeInterval(0.001))
        }
    }

    /// Başlığıyla pencere bulur (uyarı penceresi `gtk_window_list_toplevels` ile aranır).
    private func baslikliPencere(_ baslik: String) -> UnsafeMutablePointer<GtkWidget>? {
        let liste = gtk_window_list_toplevels()
        defer { g_list_free(liste) }
        var sira: UnsafeMutablePointer<GList>? = liste
        while let oge = sira {
            if let ham = oge.pointee.data {
                let widget = ham.assumingMemoryBound(to: GtkWidget.self)
                if let pencereBasligi = gtk_window_get_title(nd_window(widget)), String(cString: pencereBasligi) == baslik {
                    return widget
                }
            }
            sira = oge.pointee.next
        }
        return nil
    }

    private func uyariyiKapat() {
        if let uyari = baslikliPencere("Sıralanamadı") { gtk_window_destroy(nd_window(uyari)) }
        olaylariIsle()
    }

    /// `Kok/Kaynak/index.md` sayfasını `Kok/Hedef` altına taşıma kurulumu.
    /// `siraEngeli` ise hedefte `.sira.json` bir klasör olur; yazma root dahil herkes için başarısızdır.
    private func kurulum(siraEngeli: Bool) throws -> (panel: LinuxKenarPaneli, kok: URL, kaynak: URL, hedef: URL, temizle: () -> Void) {
        try XCTSkipUnless(GrafikTestOrtami.hazir, "GTK grafik ekranı yok.")
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NOTDEFTERI_KOK"]?.hasPrefix("/tmp/") == true,
                          "Bütünleşme testi sentetik NOTDEFTERI_KOK gerektirir.")
        let kimlik = "org.notdefteri.TasiSira67.t" + UUID().uuidString.replacingOccurrences(of: "-", with: "")
        let uygulama = try XCTUnwrap(gtk_application_new(kimlik, GApplicationFlags(rawValue: 1 << 5)))
        XCTAssertNotEqual(g_application_register(UnsafeMutableRawPointer(uygulama).assumingMemoryBound(to: GApplication.self), nil, nil), 0)
        let pencere = LinuxPencere(uygulama: uygulama)
        let kok = notlarKlasoru().appendingPathComponent("TasiSira67-" + UUID().uuidString)
        let kaynakKlasor = kok.appendingPathComponent("Kaynak")
        let hedefKlasor = kok.appendingPathComponent("Hedef")
        let varOlanKlasor = hedefKlasor.appendingPathComponent("VarOlan")
        let fm = FileManager.default
        for klasor in [kaynakKlasor, hedefKlasor, varOlanKlasor] {
            try fm.createDirectory(at: klasor, withIntermediateDirectories: true)
            try "govde".write(to: klasor.appendingPathComponent("index.md"), atomically: true, encoding: .utf8)
        }
        if siraEngeli {
            try fm.createDirectory(at: hedefKlasor.appendingPathComponent(".sira.json"), withIntermediateDirectories: true)
        }
        let panel = LinuxKenarPaneli(pencere: pencere)
        gtk_window_present(nd_window(pencere.pencere))
        olaylariIsle()
        let kaynakIcerik = kaynakKlasor.appendingPathComponent("index.md")
        // `tasi` yolu güncel ağaç üzerinden çalışır; arka plan taramasının bitmesini bekle.
        for _ in 0..<300 where !panel.tumNotUrlListesi.contains(kaynakIcerik) {
            olaylariIsle()
            GrafikTestOrtami.beklemeDongusu(0.01)
        }
        XCTAssertTrue(panel.tumNotUrlListesi.contains(kaynakIcerik), "Kaynak sayfa ağaçta bulunamadı.")
        let temizle: () -> Void = {
            self.uyariyiKapat()
            gtk_window_destroy(nd_window(pencere.pencere))
            g_object_unref(UnsafeMutableRawPointer(uygulama))
            try? fm.removeItem(at: kok)
        }
        return (panel, kok, kaynakKlasor, hedefKlasor, temizle)
    }

    /// Gerçek `tasi` yolu: Kaynak sayfası, VarOlan'ın ardına (konum 1) taşınır.
    private func tasi(_ panel: LinuxKenarPaneli, kok: URL, kaynakKlasor: URL, hedefKlasor: URL) {
        let ust = AgacDugumu(icerikURL: hedefKlasor.appendingPathComponent("index.md"), klasorURL: hedefKlasor)
        let varOlanKlasor = hedefKlasor.appendingPathComponent("VarOlan")
        let varOlan = AgacDugumu(icerikURL: varOlanKlasor.appendingPathComponent("index.md"), klasorURL: varOlanKlasor)
        let plan = BirakmaPlani(ust: ust, hedefKlasor: hedefKlasor, liste: [varOlan], konum: 1, ayniUst: false)
        let kaynak = SuruklenenSayfa(klasor: kaynakKlasor,
                                     icerik: kaynakKlasor.appendingPathComponent("index.md"),
                                     mevcutUst: kok)
        panel.tasi(kaynak, plan)
        olaylariIsle()
    }

    func testSiraYazilamazsaUyariGosterirVeSayfaTasinir() throws {
        let (panel, kok, kaynakKlasor, hedefKlasor, temizle) = try kurulum(siraEngeli: true)
        defer { temizle() }

        tasi(panel, kok: kok, kaynakKlasor: kaynakKlasor, hedefKlasor: hedefKlasor)

        XCTAssertFalse(FileManager.default.fileExists(atPath: kaynakKlasor.appendingPathComponent("index.md").path),
                       "Sayfa eski yerinde kalmamalı.")
        XCTAssertTrue(FileManager.default.fileExists(atPath: hedefKlasor.appendingPathComponent("Kaynak/index.md").path),
                      "Sayfa hedefe taşınmalı.")
        for _ in 0..<100 where baslikliPencere("Sıralanamadı") == nil {
            olaylariIsle()
            GrafikTestOrtami.beklemeDongusu(0.01)
        }
        XCTAssertNotNil(baslikliPencere("Sıralanamadı"),
                        "Sıra kaydı yazılamayınca \"Sıralanamadı\" uyarısı çıkmalı.")
        uyariyiKapat()
    }

    func testSiraYazilabilirseUyariYokVeSiraDosyasiDogru() throws {
        let (panel, kok, kaynakKlasor, hedefKlasor, temizle) = try kurulum(siraEngeli: false)
        defer { temizle() }

        tasi(panel, kok: kok, kaynakKlasor: kaynakKlasor, hedefKlasor: hedefKlasor)

        XCTAssertTrue(FileManager.default.fileExists(atPath: hedefKlasor.appendingPathComponent("Kaynak/index.md").path),
                      "Sayfa hedefe taşınmalı.")
        XCTAssertNil(baslikliPencere("Sıralanamadı"), "Sıra yazılabiliyorsa uyarı çıkmamalı.")
        let siraURL = hedefKlasor.appendingPathComponent(".sira.json")
        let veri = try Data(contentsOf: siraURL)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: veri) as? [String: Any])
        XCTAssertEqual(json["sira"] as? [String], ["VarOlan", "Kaynak"])
        XCTAssertEqual(json["sabitler"] as? [String], [])
    }
}
