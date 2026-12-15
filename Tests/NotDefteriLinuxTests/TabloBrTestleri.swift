import XCTest
import CGtk
import Foundation
import NotDefteriCekirdek
@testable import NotDefteriLinux

/// `<br>` satır sonu içeren hücrelerde kısmi silme ve tampon üzerinden yazmaya
/// devam etme. Her senaryo geniş (1500) ve dar (480, tablo sarılır; `<br>`
/// görsel satırlar arasına bölünebilir) pencerede hem belge metninde hem
/// `simdiKaydet()` sonrası disk dosyasında, geri al/yinele ile denetlenir.
final class TabloBrTestleri: XCTestCase {
    private static let gtkHazir = GrafikTestOrtami.hazir

    /// Üç sütun: dar pencerede ilk sütun 5 karaktere iner, ilk hücrenin
    /// `<br>`si iki görsel satıra bölünür. Geniş pencerede tablo sarılmaz.
    private func icerik(_ hucre: String) -> String {
        "Önce\n\n" +
        "| Başlık Bir Uzun | Başlık İki Uzun | Başlık Üç Uzun |\n" +
        "| --- | --- | --- |\n" +
        "| \(hucre) | x | y |\n" +
        "| çok uzun bir hücre metni burada | diğer uzun hücre metni de burada | üçüncü uzun hücre metni |\n" +
        "\nSonra\n"
    }

    private func bekle(_ kosul: () -> Bool) -> Bool {
        let son = Date().addingTimeInterval(3)
        repeat {
            while g_main_context_iteration(nil, 0) != 0 {}
            if kosul() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.002))
        } while Date() < son
        return kosul()
    }

    private func pompala(_ sure: Double = 0.05) {
        let son = Date().addingTimeInterval(sure)
        repeat {
            while g_main_context_iteration(nil, 0) != 0 {}
            RunLoop.current.run(until: Date().addingTimeInterval(0.002))
        } while Date() < son
    }

    private func ac(_ icerik: String, _ en: Int32) throws -> (pencere: LinuxPencere, editor: LinuxEditor, url: URL) {
        let uygulama = try XCTUnwrap(gtk_application_new("org.notdefteri.TabloBr-" + UUID().uuidString,
                                                          GApplicationFlags(rawValue: 1 << 5)))
        let pencere = LinuxPencere(uygulama: uygulama)
        let editor = LinuxEditor(pencere: pencere)
        pencere.editor = editor
        LinuxGorseller.kur(pencere: pencere, editor: editor)
        LinuxTablolar.kur(editor: editor)
        let klasor = notlarKlasoru().appendingPathComponent("TabloBr-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: klasor, withIntermediateDirectories: true)
        let url = klasor.appendingPathComponent("index.md")
        try icerik.write(to: url, atomically: true, encoding: .utf8)
        gtk_window_set_default_size(nd_window(pencere.pencere), en, 900)
        var acildi = false
        editor.notuAc(url) { acildi = $0 }
        guard bekle({ acildi }) else { XCTFail("Sentetik not açılamadı"); return (pencere, editor, url) }
        gtk_window_present(nd_window(pencere.pencere))
        XCTAssertTrue(bekle { gtk_widget_get_mapped(editor.metinGorunumu) != 0 })
        XCTAssertTrue(bekle {
            guard let model = LinuxTablolar.kayitlar(editor: editor).first?.model,
                  let guncel = LinuxTablolar.enCokKarakterSutunu(editor: editor) else { return false }
            return model.gorsel().metin == model.sinirlayarak(guncel).gorsel().metin
        }, "açılışta tablo güncel sınıra sarılmalı")
        return (pencere, editor, url)
    }

    private func hedefeKadar(_ editor: LinuxEditor, _ hedef: String, ileri: Bool) -> Bool {
        for _ in 0..<400 {
            if markdownMetniUret(editor.belge) == hedef { return true }
            let once = markdownMetniUret(editor.belge)
            editor.geriAlIstendi(ileri: ileri)
            pompala(0.02)
            if markdownMetniUret(editor.belge) == once, markdownMetniUret(editor.belge) != hedef { return false }
        }
        return markdownMetniUret(editor.belge) == hedef
    }

    /// Ortak denetim: sonuç belgede ve diskte, geri al ilk metni, yinele sonucu verir.
    private func ortakDenetim(_ editor: LinuxEditor, _ url: URL, ilk: String, sonuc: String) throws {
        XCTAssertEqual(markdownMetniUret(editor.belge), sonuc)
        XCTAssertTrue(editor.simdiKaydet())
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), sonuc, "diskteki kayıt")
        XCTAssertTrue(hedefeKadar(editor, ilk, ileri: false), "hepsi geri alınmalı")
        XCTAssertTrue(hedefeKadar(editor, sonuc, ileri: true), "hepsi yinelenmeli")
        XCTAssertTrue(editor.simdiKaydet())
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), sonuc, "yinele sonrası diskteki kayıt")
    }

    private func senaryo(_ en: Int32, _ hucre: String, _ sonucHucre: String,
                         islev: (LinuxPencere, LinuxEditor) -> Void) throws {
        let ilk = icerik(hucre), sonuc = icerik(sonucHucre)
        let (pencere, editor, url) = try ac(ilk, en)
        defer {
            gtk_window_destroy(nd_window(pencere.pencere))
            try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
        }
        XCTAssertEqual(markdownMetniUret(editor.belge), ilk)
        islev(pencere, editor)
        pompala()
        try ortakDenetim(editor, url, ilk: ilk, sonuc: sonuc)
    }

    /// Hücre görünür metninde konumun belge konumu (sarılmış parçalar dahil).
    private func yer(_ editor: LinuxEditor, _ gorunen: Int) -> Int? {
        guard let kayit = LinuxTablolar.kayitlar(editor: editor).first,
              let pos = LinuxTablolar.gorselKonumu(model: kayit.model, satir: 1, sutun: 0,
                                                   gorunenKonum: gorunen) else { return nil }
        return kayit.aralik.location + pos
    }

    private func odakGirisi(_ pencere: LinuxPencere) -> UnsafeMutablePointer<GtkWidget>? {
        guard let odak = gtk_window_get_focus(nd_window(pencere.pencere)),
              g_type_check_instance_is_a(UnsafeMutableRawPointer(odak).assumingMemoryBound(to: GTypeInstance.self),
                                         gtk_text_get_type()) != 0 else { return nil }
        return odak
    }

    /// İlk harf tampon üzerinden: `planla` hücre girişini açıp imleci ekleme yerine koymalı.
    private func tamponaYaz(_ pencere: LinuxPencere, _ editor: LinuxEditor, _ gorunen: Int, _ metin: String) {
        guard let konum = yer(editor, gorunen) else { XCTFail("hücre konumu bulunamadı"); return }
        LinuxMetinDonusumu.secimiAyarla(editor.tampon, NSRange(location: konum, length: 0))
        gtk_text_buffer_insert_interactive_at_cursor(editor.tampon, metin, -1, 1)
        XCTAssertTrue(bekle { self.odakGirisi(pencere) != nil }, "yazma hücre girişini açmalı")
    }

    /// Sonraki harfler odaktaki girişin kendi imleç konumuna eklenir;
    /// `insert_text` imleci ilerletmediğinden konum eklenen metnin sonuna alınır.
    private func giriseYaz(_ pencere: LinuxPencere, _ metin: String) {
        guard let giris = odakGirisi(pencere) else { XCTFail("odakta hücre girişi yok"); return }
        var konum = gtk_editable_get_position(OpaquePointer(giris))
        gtk_editable_insert_text(OpaquePointer(giris), metin, -1, &konum)
        gtk_editable_set_position(OpaquePointer(giris), konum)
        pompala()
    }

    private func araligiSil(_ editor: LinuxEditor, _ bas: Int, _ son: Int) {
        guard let a = yer(editor, bas), let z = yer(editor, son) else { XCTFail("silme aralığı bulunamadı"); return }
        var i = LinuxMetinDonusumu.iter(editor.tampon, a), j = LinuxMetinDonusumu.iter(editor.tampon, z)
        gtk_text_buffer_delete_interactive(editor.tampon, &i, &j, 1)
        pompala()
    }

    private func tekSil(_ editor: LinuxEditor, _ gorunen: Int, geri: Bool) {
        guard let konum = yer(editor, gorunen) else { XCTFail("silme konumu bulunamadı"); return }
        var i = LinuxMetinDonusumu.iter(editor.tampon, konum)
        if geri {
            gtk_text_buffer_backspace(editor.tampon, &i, 1, 1)
        } else {
            var son = i
            gtk_text_iter_forward_cursor_position(&son)
            gtk_text_buffer_delete_interactive(editor.tampon, &i, &son, 1)
        }
        pompala()
    }

    /// Bugün de geçen davranışlar: ikinci satırda yazma ve ilk iki harfi silme.
    func testBrEklemeVeSilmeRegresyonu() throws {
        try XCTSkipUnless(Self.gtkHazir, "GTK grafik ekranı yok.")
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NOTDEFTERI_KOK"]?.hasPrefix("/tmp/") == true,
                          "Bütünleşme testi sentetik NOTDEFTERI_KOK gerektirir.")
        for en in [480 as Int32, 1500] {
            try senaryo(en, "ilk<br>ikinci", "ilk<br>ikZinci") { pencere, editor in
                tamponaYaz(pencere, editor, 9, "Z")
            }
            try senaryo(en, "ilk<br>ikinci", "ilk<br>inci") { _, editor in
                araligiSil(editor, 7, 9)
            }
        }
    }

    /// `<br>`nin herhangi bir karakterine dokunan silme satır sonunun tamamını siler.
    func testBrKismiSilmeSatirSonunuSiler() throws {
        try XCTSkipUnless(Self.gtkHazir, "GTK grafik ekranı yok.")
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NOTDEFTERI_KOK"]?.hasPrefix("/tmp/") == true,
                          "Bütünleşme testi sentetik NOTDEFTERI_KOK gerektirir.")
        for en in [480 as Int32, 1500] {
            // `<br>` önünde Delete, arkasında Backspace.
            try senaryo(en, "ilk<br>ikinci", "ilkikinci") { _, editor in tekSil(editor, 3, geri: false) }
            try senaryo(en, "ilk<br>ikinci", "ilkikinci") { _, editor in tekSil(editor, 7, geri: true) }
            // `<br>`nin her kısmi alt aralığı.
            for (bas, son) in [(3, 4), (4, 5), (5, 6), (6, 7), (3, 5), (4, 6), (5, 7), (3, 6), (4, 7)] {
                try senaryo(en, "ilk<br>ikinci", "ilkikinci") { _, editor in araligiSil(editor, bas, son) }
            }
            // Karışık aralık: `il[k<b]r>` -> `ilikinci`.
            try senaryo(en, "ilk<br>ikinci", "ilikinci") { _, editor in araligiSil(editor, 2, 5) }
        }
    }

    /// `<br>` iki görsel satıra bölününce ilk parçadan dolguya taşan silme de satır sonunu siler;
    /// yalnız dolgudaki silme hiçbir şeyi değiştirmez.
    func testBrBolununceDolguyaTasanSilme() throws {
        try XCTSkipUnless(Self.gtkHazir, "GTK grafik ekranı yok.")
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NOTDEFTERI_KOK"]?.hasPrefix("/tmp/") == true,
                          "Bütünleşme testi sentetik NOTDEFTERI_KOK gerektirir.")
        func parca(_ editor: LinuxEditor) -> (bas: Int, son: Int, kaynakSonu: Int)? {
            guard let kayit = LinuxTablolar.kayitlar(editor: editor).first,
                  let p = kayit.model.hucreParcalari(satir: 1, sutun: 0)?.first else { return nil }
            return (kayit.aralik.location + p.gorselAralik.location,
                    kayit.aralik.location + NSMaxRange(p.gorselAralik), NSMaxRange(p.kaynakAralik))
        }
        func sil(_ editor: LinuxEditor, _ bas: Int, _ son: Int) {
            var i = LinuxMetinDonusumu.iter(editor.tampon, bas), j = LinuxMetinDonusumu.iter(editor.tampon, son)
            gtk_text_buffer_delete_interactive(editor.tampon, &i, &j, 1)
            pompala()
        }
        let (pencere, editor, url) = try ac(icerik("ilk<br>ikinci"), 480)
        let bolunuyor = parca(editor).map { (4...6).contains($0.kaynakSonu) } ?? false
        gtk_window_destroy(nd_window(pencere.pencere))
        try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
        if bolunuyor {
            try senaryo(480, "ilk<br>ikinci", "ilkikinci") { _, editor in
                guard let p = parca(editor) else { XCTFail("parça yok"); return }
                sil(editor, p.bas + 3, p.son + 1)
            }
            try senaryo(480, "ilk<br>ikinci", "ilk<br>ikinci") { _, editor in
                guard let p = parca(editor) else { XCTFail("parça yok"); return }
                sil(editor, p.son, p.son + 1)
            }
        }
        try senaryo(1500, "ilk<br>ikinci", "ilk<br>ikinci") { _, editor in
            guard let p = parca(editor) else { XCTFail("parça yok"); return }
            sil(editor, p.son, p.son + 1)
        }
    }

    /// Tamponla ilk harf, girişle sonrakiler: imleç ekleme yerinde kalmalı.
    func testBrArtArdaYazmaImleciKorur() throws {
        try XCTSkipUnless(Self.gtkHazir, "GTK grafik ekranı yok.")
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NOTDEFTERI_KOK"]?.hasPrefix("/tmp/") == true,
                          "Bütünleşme testi sentetik NOTDEFTERI_KOK gerektirir.")
        for en in [480 as Int32, 1500] {
            try senaryo(en, "ilk<br>ikinci", "ilk<br>ikZQinci") { pencere, editor in
                tamponaYaz(pencere, editor, 9, "Z")
                giriseYaz(pencere, "Q")
            }
            try senaryo(en, "ilk<br>ikinci", "ilk<br>ikZQRinci") { pencere, editor in
                tamponaYaz(pencere, editor, 9, "Z")
                giriseYaz(pencere, "Q")
                giriseYaz(pencere, "R")
            }
            // Silmeden sonra da imleç silinen yerde kalmalı.
            try senaryo(en, "ilk<br>ikinci", "ilk<br>ZQinci") { pencere, editor in
                araligiSil(editor, 7, 9)
                giriseYaz(pencere, "Z")
                giriseYaz(pencere, "Q")
            }
        }
    }

    /// Seçimi yazıyla değiştirme (delete + insert aynı turda), ardından ikinci harf.
    func testBrSecimDegistirmeVeIkinciHarf() throws {
        try XCTSkipUnless(Self.gtkHazir, "GTK grafik ekranı yok.")
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NOTDEFTERI_KOK"]?.hasPrefix("/tmp/") == true,
                          "Bütünleşme testi sentetik NOTDEFTERI_KOK gerektirir.")
        for en in [480 as Int32, 1500] {
            try senaryo(en, "ilk<br>ikinci", "ilk<br>ZQnci") { pencere, editor in
                guard let bas = yer(editor, 7), let son = yer(editor, 10) else { XCTFail("seçim bulunamadı"); return }
                LinuxMetinDonusumu.secimiAyarla(editor.tampon, NSRange(location: bas, length: son - bas))
                gtk_text_buffer_delete_selection(editor.tampon, 1, 1)
                gtk_text_buffer_insert_interactive_at_cursor(editor.tampon, "Z", -1, 1)
                XCTAssertTrue(bekle { self.odakGirisi(pencere) != nil }, "değiştirme hücre girişini açmalı")
                giriseYaz(pencere, "Q")
            }
            try senaryo(en, "ilk<br>ikinci", "ilZQikinci") { pencere, editor in
                guard let bas = yer(editor, 2), let son = yer(editor, 5) else { XCTFail("seçim bulunamadı"); return }
                LinuxMetinDonusumu.secimiAyarla(editor.tampon, NSRange(location: bas, length: son - bas))
                gtk_text_buffer_delete_selection(editor.tampon, 1, 1)
                gtk_text_buffer_insert_interactive_at_cursor(editor.tampon, "Z", -1, 1)
                XCTAssertTrue(bekle { self.odakGirisi(pencere) != nil }, "değiştirme hücre girişini açmalı")
                giriseYaz(pencere, "Q")
            }
        }
    }

    /// Emoji (UTF-16'da iki birim) ve birleşik karakterde giriş imleci skaler sayar.
    func testBrEmojiVeBirlesikKarakter() throws {
        try XCTSkipUnless(Self.gtkHazir, "GTK grafik ekranı yok.")
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NOTDEFTERI_KOK"]?.hasPrefix("/tmp/") == true,
                          "Bütünleşme testi sentetik NOTDEFTERI_KOK gerektirir.")
        for en in [480 as Int32, 1500] {
            try senaryo(en, "a😀<br>b😀c", "a😀<br>bZQR😀c") { pencere, editor in
                tamponaYaz(pencere, editor, 8, "Z")
                giriseYaz(pencere, "Q")
                giriseYaz(pencere, "R")
            }
            try senaryo(en, "a😀e\u{0301}<br>b😀c", "a😀e\u{0301}<br>bZQ😀c") { pencere, editor in
                tamponaYaz(pencere, editor, 10, "Z")
                giriseYaz(pencere, "Q")
            }
        }
    }

    /// Ardaşık iki satır sonu: arasına yazma, birini kısmen silme, ikisini birden silme.
    func testBrArdisikSatirSonlari() throws {
        try XCTSkipUnless(Self.gtkHazir, "GTK grafik ekranı yok.")
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NOTDEFTERI_KOK"]?.hasPrefix("/tmp/") == true,
                          "Bütünleşme testi sentetik NOTDEFTERI_KOK gerektirir.")
        for en in [480 as Int32, 1500] {
            try senaryo(en, "bir<br><br>üç", "bir<br>ZQ<br>üç") { pencere, editor in
                tamponaYaz(pencere, editor, 7, "Z")
                giriseYaz(pencere, "Q")
            }
            try senaryo(en, "bir<br><br>üç", "bir<br>üç") { _, editor in araligiSil(editor, 3, 4) }
            try senaryo(en, "bir<br><br>üç", "birüç") { _, editor in araligiSil(editor, 6, 8) }
        }
    }
}
