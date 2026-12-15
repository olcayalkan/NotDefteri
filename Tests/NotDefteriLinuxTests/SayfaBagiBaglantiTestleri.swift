import XCTest
import CGtk
import Foundation
import NotDefteriCekirdek
@testable import NotDefteriLinux

/// #62: Sayfa bağına web adresi uygulanınca iki bağ birlikte kalmamalı; bağın bir bölümü
/// seçiliyse ya da imleç bağın içindeyse dışarıda kalan parçalar geçersiz sayfa bağı taşımamalı.
/// Kaydedilip yeniden açılınca metin ve bağ öznitelikleri açıkken görünenle aynı olmalı.
final class SayfaBagiBaglantiTestleri: XCTestCase {
    private func olaylariIsle() {
        for _ in 0..<3 {
            while g_main_context_iteration(nil, 0) != 0 {}
            RunLoop.current.run(until: Date().addingTimeInterval(0.001))
        }
    }

    /// Pencere/editör kurulumu SecimKorumaTestleri ile aynı; araçlar `nd-duzenleme-araclari`
    /// verisinin tutulduğu bul çubuğundan alınır (LinuxBlokMenusu.kur'un saklama yolu).
    private func kurulum(_ icerik: String) throws -> (editor: LinuxEditor, araclar: LinuxDuzenlemeAraclari, temizle: () -> Void) {
        try XCTSkipUnless(GrafikTestOrtami.hazir, "GTK grafik ekranı yok.")
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NOTDEFTERI_KOK"]?.hasPrefix("/tmp/") == true,
                          "Bütünleşme testi sentetik NOTDEFTERI_KOK gerektirir.")
        let kimlik = "org.notdefteri.SayfaBagiBaglanti.t" + UUID().uuidString.replacingOccurrences(of: "-", with: "")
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
        let araclar = try XCTUnwrap(araclariBul(pencere), "Düzenleme araçları bulunamadı.")
        let klasor = notlarKlasoru().appendingPathComponent("SayfaBagiBaglanti-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: klasor, withIntermediateDirectories: true)
        let url = klasor.appendingPathComponent("index.md")
        try icerik.write(to: url, atomically: true, encoding: .utf8)
        var acildi = false
        editor.notuAc(url) { acildi = $0 }
        olaylariIsle()
        XCTAssertTrue(acildi)
        gtk_window_present(nd_window(pencere.pencere))
        olaylariIsle()
        gtk_widget_grab_focus(editor.metinGorunumu)
        let temizle: () -> Void = {
            gtk_window_destroy(nd_window(pencere.pencere))
            g_object_unref(UnsafeMutableRawPointer(uygulama))
            try? FileManager.default.removeItem(at: klasor)
        }
        return (editor, araclar, temizle)
    }

    private func araclariBul(_ pencere: LinuxPencere) -> LinuxDuzenlemeAraclari? {
        var cocuk = gtk_widget_get_first_child(pencere.editorYuvasi)
        while let mevcut = cocuk {
            if let veri = g_object_get_data(UnsafeMutableRawPointer(mevcut).assumingMemoryBound(to: GObject.self), "nd-duzenleme-araclari") {
                return Unmanaged<LinuxDuzenlemeAraclari>.fromOpaque(veri).takeUnretainedValue()
            }
            cocuk = gtk_widget_get_next_sibling(mevcut)
        }
        return nil
    }

    /// Gerçek yol: `baglantiAc` (Ctrl+K) → URL girişi → `baglantiUygula`.
    private func baglantiUygula(_ araclar: LinuxDuzenlemeAraclari, _ url: String) {
        araclar.baglantiAc()
        olaylariIsle()
        gtk_editable_set_text(OpaquePointer(araclar.urlGirisi), url)
        araclar.baglantiUygula()
        olaylariIsle()
    }

    private func sayfaBagi(_ metin: NSAttributedString, _ konum: Int) -> String? {
        guard konum >= 0, konum < metin.length else { return nil }
        return metin.attribute(kSayfaBagiAnahtari, at: konum, effectiveRange: nil) as? String
    }

    private func baglanti(_ metin: NSAttributedString, _ konum: Int) -> URL? {
        guard konum >= 0, konum < metin.length else { return nil }
        return metin.attribute(kBaglantiAnahtari, at: konum, effectiveRange: nil) as? URL
    }

    private func sayfaBagiVarMi(_ metin: NSAttributedString) -> Bool {
        guard metin.length > 0 else { return false }
        var varMi = false
        metin.enumerateAttribute(kSayfaBagiAnahtari, in: NSRange(location: 0, length: metin.length)) { deger, _, _ in
            if deger != nil { varMi = true }
        }
        return varMi
    }

    /// Kaydedilip yeniden açılınca görünenle aynı mı: Markdown'a çevirip geri okur.
    private func yenidenAc(_ editor: LinuxEditor) -> NSAttributedString {
        markdowndenAttributedStringUret(markdownMetniUret(editor.belge))
    }

    func testTamSecimSayfaBaginiKaldirirVeTekGeriAlmaGeriGetirir() throws {
        let (editor, araclar, temizle) = try kurulum("[[Sayfa]]")
        defer { temizle() }
        let belge = editor.belge
        XCTAssertEqual(belge.string, "[[Sayfa]]")
        XCTAssertEqual(sayfaBagi(belge, 0), "Sayfa", "Önkoşul: metin sayfa bağı olarak açılmalı.")

        LinuxMetinDonusumu.secimiAyarla(editor.tampon, NSRange(location: 0, length: belge.length))
        olaylariIsle()
        baglantiUygula(araclar, "https://example.com")

        let yeni = editor.belge
        XCTAssertEqual(yeni.string, "[[Sayfa]]", "Metin değişmemeli.")
        XCTAssertFalse(sayfaBagiVarMi(yeni), "Sayfa bağı web adresiyle birlikte kalmamalı.")
        XCTAssertEqual(baglanti(yeni, 0)?.absoluteString, "https://example.com")
        XCTAssertEqual(baglanti(yeni, yeni.length - 1)?.absoluteString, "https://example.com")

        let yeniden = yenidenAc(editor)
        XCTAssertEqual(yeniden.string, yeni.string)
        XCTAssertFalse(sayfaBagiVarMi(yeniden), "Kaydedilip açılınca sayfa bağı geri gelmemeli.")
        XCTAssertEqual(baglanti(yeniden, 0)?.absoluteString, "https://example.com")

        editor.geriAlIstendi(ileri: false)
        olaylariIsle()
        let geri = editor.belge
        XCTAssertEqual(geri.string, "[[Sayfa]]")
        XCTAssertEqual(sayfaBagi(geri, 0), "Sayfa", "Tek geri alma sayfa bağını geri getirmeli.")
        XCTAssertNil(baglanti(geri, 0), "Tek geri alma web adresini kaldırmalı.")
    }

    func testBosURLSayfaBaginiKorur() throws {
        let (editor, araclar, temizle) = try kurulum("[[Sayfa]]")
        defer { temizle() }
        let belge = editor.belge
        XCTAssertEqual(sayfaBagi(belge, 0), "Sayfa", "Önkoşul: metin sayfa bağı olarak açılmalı.")

        LinuxMetinDonusumu.secimiAyarla(editor.tampon, NSRange(location: 0, length: belge.length))
        olaylariIsle()
        baglantiUygula(araclar, "")

        let yeni = editor.belge
        XCTAssertEqual(yeni.string, "[[Sayfa]]")
        XCTAssertEqual(sayfaBagi(yeni, 0), "Sayfa", "Boş URL sayfa bağını kaldırmamalı.")
        XCTAssertNil(baglanti(yeni, 0))
        XCTAssertTrue(sayfaBagiVarMi(yenidenAc(editor)), "Yeniden açılınca da sayfa bağı kalmalı.")
    }

    func testKismiSecimDisardaKalanParcalariSayfaBagsizBirakir() throws {
        let (editor, araclar, temizle) = try kurulum("[[Sayfa]]")
        defer { temizle() }
        let belge = editor.belge
        XCTAssertEqual(sayfaBagi(belge, 0), "Sayfa", "Önkoşul: metin sayfa bağı olarak açılmalı.")

        // "[[Sayfa]]" içinde "Say" (2..<5).
        LinuxMetinDonusumu.secimiAyarla(editor.tampon, NSRange(location: 2, length: 3))
        olaylariIsle()
        baglantiUygula(araclar, "https://example.com")

        let yeni = editor.belge
        XCTAssertEqual(yeni.string, "[[Sayfa]]", "Metin değişmemeli.")
        XCTAssertFalse(sayfaBagiVarMi(yeni), "`[[` ve `fa]]` parçaları sayfa bağı taşımamalı.")
        XCTAssertEqual(baglanti(yeni, 2)?.absoluteString, "https://example.com")
        XCTAssertNil(baglanti(yeni, 0), "Seçim dışı sol parça web bağı almamalı.")
        XCTAssertNil(baglanti(yeni, 8), "Seçim dışı sağ parça web bağı almamalı.")

        let yeniden = yenidenAc(editor)
        XCTAssertEqual(yeniden.string, yeni.string)
        XCTAssertFalse(sayfaBagiVarMi(yeniden), "Kaydedilip açılınca parçalar sayfa bağı olmamalı.")
        XCTAssertEqual(baglanti(yeniden, 2)?.absoluteString, "https://example.com")
        XCTAssertNil(baglanti(yeniden, 0))
        XCTAssertNil(baglanti(yeniden, 8))
    }

    func testImlecBagIcindaykenURLSayfaBaginiKaldirir() throws {
        let (editor, araclar, temizle) = try kurulum("[[Sayfa]]")
        defer { temizle() }
        let belge = editor.belge
        XCTAssertEqual(sayfaBagi(belge, 0), "Sayfa", "Önkoşul: metin sayfa bağı olarak açılmalı.")

        // İmleç "Say|fa" arasında (5), seçimsiz URL eklenir.
        LinuxMetinDonusumu.secimiAyarla(editor.tampon, NSRange(location: 5, length: 0))
        olaylariIsle()
        baglantiUygula(araclar, "https://example.com")

        let eklenen = ("https://example.com" as NSString).length
        let yeni = editor.belge
        XCTAssertEqual(yeni.string, "[[Sayhttps://example.comfa]]")
        XCTAssertFalse(sayfaBagiVarMi(yeni), "Bölünen bağın parçaları ve eklenen metin sayfa bağı taşımamalı.")
        XCTAssertEqual(baglanti(yeni, 5)?.absoluteString, "https://example.com")
        XCTAssertEqual(baglanti(yeni, 5 + eklenen - 1)?.absoluteString, "https://example.com")
        XCTAssertNil(baglanti(yeni, 0))
        XCTAssertNil(baglanti(yeni, yeni.length - 1))

        let yeniden = yenidenAc(editor)
        XCTAssertEqual(yeniden.string, yeni.string)
        XCTAssertFalse(sayfaBagiVarMi(yeniden), "Kaydedilip açılınca parçalar sayfa bağı olmamalı.")
        XCTAssertEqual(baglanti(yeniden, 5)?.absoluteString, "https://example.com")
    }

    func testBitişikAyniHedefliBaglardanIlkineURLUygulanincaIkinciKorunur() throws {
        let (editor, araclar, temizle) = try kurulum("[[A]][[A]]")
        defer { temizle() }
        let belge = editor.belge
        XCTAssertEqual(belge.string, "[[A]][[A]]")
        XCTAssertEqual(sayfaBagi(belge, 0), "A", "Önkoşul: ilk bağ sayfa bağı olarak açılmalı.")
        XCTAssertEqual(sayfaBagi(belge, 5), "A", "Önkoşul: ikinci bağ sayfa bağı olarak açılmalı.")

        // İlk bağ bütün seçilir (0..<5); bitişiğindeki ikinci bağa dokunulmaz.
        LinuxMetinDonusumu.secimiAyarla(editor.tampon, NSRange(location: 0, length: 5))
        olaylariIsle()
        baglantiUygula(araclar, "https://example.com")

        let yeni = editor.belge
        XCTAssertEqual(yeni.string, "[[A]][[A]]", "Metin değişmemeli.")
        XCTAssertNil(sayfaBagi(yeni, 0), "Seçilen ilk bağ sayfa bağını yitirmeli.")
        XCTAssertNil(sayfaBagi(yeni, 4))
        XCTAssertEqual(baglanti(yeni, 0)?.absoluteString, "https://example.com")
        XCTAssertEqual(baglanti(yeni, 4)?.absoluteString, "https://example.com")
        XCTAssertEqual(sayfaBagi(yeni, 5), "A", "Dokunulmayan ikinci bağ sayfa bağı kalmalı.")
        XCTAssertEqual(sayfaBagi(yeni, 9), "A", "Dokunulmayan ikinci bağ sayfa bağı kalmalı.")
        XCTAssertNil(baglanti(yeni, 5), "İkinci bağ web bağı almamalı.")
        XCTAssertNil(baglanti(yeni, 9))

        let yeniden = yenidenAc(editor)
        XCTAssertEqual(yeniden.string, yeni.string)
        XCTAssertNil(sayfaBagi(yeniden, 0), "Kaydedilip açılınca ilk bağ sayfa bağı olmamalı.")
        XCTAssertEqual(baglanti(yeniden, 0)?.absoluteString, "https://example.com")
        XCTAssertEqual(sayfaBagi(yeniden, 5), "A", "Kaydedilip açılınca ikinci bağ sayfa bağı kalmalı.")
        XCTAssertEqual(sayfaBagi(yeniden, 9), "A", "Kaydedilip açılınca ikinci bağ sayfa bağı kalmalı.")
        XCTAssertNil(baglanti(yeniden, 5))
    }

    func testImlecIkiBaginArasindaykenURLIkiBagiDaKorur() throws {
        let (editor, araclar, temizle) = try kurulum("[[A]][[A]]")
        defer { temizle() }
        let belge = editor.belge
        XCTAssertEqual(belge.string, "[[A]][[A]]")
        XCTAssertEqual(sayfaBagi(belge, 0), "A", "Önkoşul: ilk bağ sayfa bağı olarak açılmalı.")
        XCTAssertEqual(sayfaBagi(belge, 5), "A", "Önkoşul: ikinci bağ sayfa bağı olarak açılmalı.")

        // İmleç iki bağın tam arasında (5), seçimsiz URL eklenir.
        LinuxMetinDonusumu.secimiAyarla(editor.tampon, NSRange(location: 5, length: 0))
        olaylariIsle()
        baglantiUygula(araclar, "https://example.com")

        let eklenen = ("https://example.com" as NSString).length
        let ikinci = 5 + eklenen
        let yeni = editor.belge
        XCTAssertEqual(yeni.string, "[[A]]https://example.com[[A]]")
        XCTAssertEqual(sayfaBagi(yeni, 0), "A", "İlk bağ sayfa bağı kalmalı.")
        XCTAssertEqual(sayfaBagi(yeni, 4), "A", "İlk bağ sayfa bağı kalmalı.")
        XCTAssertEqual(sayfaBagi(yeni, ikinci), "A", "İkinci bağ sayfa bağı kalmalı.")
        XCTAssertEqual(sayfaBagi(yeni, yeni.length - 1), "A", "İkinci bağ sayfa bağı kalmalı.")
        XCTAssertNil(sayfaBagi(yeni, 5), "Eklenen metin sayfa bağı taşımamalı.")
        XCTAssertNil(sayfaBagi(yeni, ikinci - 1), "Eklenen metin sayfa bağı taşımamalı.")
        XCTAssertEqual(baglanti(yeni, 5)?.absoluteString, "https://example.com")
        XCTAssertEqual(baglanti(yeni, ikinci - 1)?.absoluteString, "https://example.com")
        XCTAssertNil(baglanti(yeni, 0), "Bağlar web bağı almamalı.")
        XCTAssertNil(baglanti(yeni, ikinci))

        let yeniden = yenidenAc(editor)
        XCTAssertEqual(yeniden.string, yeni.string)
        XCTAssertEqual(sayfaBagi(yeniden, 0), "A", "Kaydedilip açılınca ilk bağ sayfa bağı kalmalı.")
        XCTAssertEqual(sayfaBagi(yeniden, ikinci), "A", "Kaydedilip açılınca ikinci bağ sayfa bağı kalmalı.")
        XCTAssertNil(sayfaBagi(yeniden, 5), "Kaydedilip açılınca eklenen metin sayfa bağı taşımamalı.")
        XCTAssertEqual(baglanti(yeniden, 5)?.absoluteString, "https://example.com")
    }

    func testKomsuSayfaBaglariKorunur() throws {
        let (editor, araclar, temizle) = try kurulum("[[A]] metin [[B]]")
        defer { temizle() }
        let belge = editor.belge
        XCTAssertEqual(sayfaBagi(belge, 0), "A", "Önkoşul: ilk metin sayfa bağı olarak açılmalı.")
        XCTAssertEqual(sayfaBagi(belge, 12), "B", "Önkoşul: ikinci metin sayfa bağı olarak açılmalı.")

        // "metin" (6..<11) seçilir; komşu bağlara değen seçim yok.
        LinuxMetinDonusumu.secimiAyarla(editor.tampon, NSRange(location: 6, length: 5))
        olaylariIsle()
        baglantiUygula(araclar, "https://example.com")

        let yeni = editor.belge
        XCTAssertEqual(yeni.string, "[[A]] metin [[B]]", "Metin değişmemeli.")
        XCTAssertEqual(sayfaBagi(yeni, 0), "A", "Komşu sayfa bağı korunmalı.")
        XCTAssertEqual(sayfaBagi(yeni, 12), "B", "Komşu sayfa bağı korunmalı.")
        XCTAssertNil(sayfaBagi(yeni, 6))
        XCTAssertEqual(baglanti(yeni, 6)?.absoluteString, "https://example.com")
        XCTAssertNil(baglanti(yeni, 0))
        XCTAssertNil(baglanti(yeni, 12))

        let yeniden = yenidenAc(editor)
        XCTAssertEqual(yeniden.string, yeni.string)
        XCTAssertEqual(sayfaBagi(yeniden, 0), "A")
        XCTAssertEqual(sayfaBagi(yeniden, 12), "B")
        XCTAssertEqual(baglanti(yeniden, 6)?.absoluteString, "https://example.com")
    }
}
