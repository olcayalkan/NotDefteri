import XCTest
import CGtk
import Foundation
import NotDefteriCekirdek
@testable import NotDefteriLinux

/// Programatik değişiklikler (yapıştırma, bul-değiştir, silme, biçim, blok menüsü)
/// tablo hücresine dokununca modele işlenmeli; dar (sarılmış) ve geniş (sarılmamış)
/// pencerede kayıt metni aynı olmalı, geri al/yinele ve genişlik değişimi bozulmamalı.
final class TabloProgramatikTestleri: XCTestCase {
    private static let gtkHazir = GrafikTestOrtami.hazir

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

    private var icerik: String {
        "Önce kalın burada.\n\n" +
        "| Özellik Adı | Linux GTK4 Durumu ve Detaylı Açıklama | Beklenen Görsel Davranış | Öncelik |\n" +
        "| --- | --- | --- | --- |\n" +
        "| Tablo Hücre Düzenleme | Pencere daraldığında uzun metinli sütunların sarılması veya taşması | Yatayda pencereyi kilitlememeli ve okunabilir kalmalı | Yüksek |\n" +
        "| Punto Ölçekleme | 24pt ve 28pt metinlerde satır yüksekliği ve kırpılma | Harflerin alt ve üst uzantıları kesilmemeli | Yüksek |\n" +
        "\nSonra kalın burada.\n"
    }

    private func ac(_ icerik: String, _ en: Int32, bul: Bool = false) throws -> (pencere: LinuxPencere, editor: LinuxEditor, url: URL) {
        let uygulama = try XCTUnwrap(gtk_application_new("org.notdefteri.TabloProgramatik-" + UUID().uuidString,
                                                          GApplicationFlags(rawValue: 1 << 5)))
        let pencere = LinuxPencere(uygulama: uygulama)
        let editor = LinuxEditor(pencere: pencere)
        pencere.editor = editor
        LinuxGorseller.kur(pencere: pencere, editor: editor)
        LinuxTablolar.kur(editor: editor)
        if bul { LinuxBlokMenusu.kur(pencere: pencere, editor: editor) }
        let klasor = notlarKlasoru().appendingPathComponent("TabloProgramatik-" + UUID().uuidString)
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
            // Zaten sığan tabloya sınır yazılmaz; ölçüt görselin güncel sınırdakiyle aynı olmasıdır.
            return model.gorsel().metin == model.sinirlayarak(guncel).gorsel().metin
        }, "açılışta tablo güncel sınıra sarılmalı")
        return (pencere, editor, url)
    }

    private func boyutuDegistir(_ pencere: LinuxPencere, _ editor: LinuxEditor, _ en: Int32) {
        gtk_window_set_default_size(nd_window(pencere.pencere), en, 900)
        gtk_widget_set_size_request(pencere.pencere, en, 900)
        gtk_widget_queue_resize(pencere.pencere)
        XCTAssertTrue(bekle {
            let kayitlar = LinuxTablolar.kayitlar(editor: editor)
            guard let sinir = kayitlar.first?.model.enCokKarakterSutunu,
                  let guncel = LinuxTablolar.enCokKarakterSutunu(editor: editor) else { return kayitlar.isEmpty }
            return sinir == guncel
        }, "\(en) px genişlikte tablo güncel sınıra sarılmalı")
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

    /// Hücre görünür metninde konumun belge konumu.
    private func hucreKonumu(_ editor: LinuxEditor, satir: Int, sutun: Int, gorunen: Int) -> Int? {
        guard let kayit = LinuxTablolar.kayitlar(editor: editor).first,
              let pos = LinuxTablolar.gorselKonumu(model: kayit.model, satir: satir, sutun: sutun,
                                                   gorunenKonum: gorunen) else { return nil }
        return kayit.aralik.location + pos
    }

    /// Hücredeki sözcüğün görsel aralığı (sarılmış parçalar arası çerçeveyi de kapsayabilir).
    private func sozcukAraligi(_ editor: LinuxEditor, satir: Int, sutun: Int, sozcuk: String) -> NSRange? {
        guard let kayit = LinuxTablolar.kayitlar(editor: editor).first,
              let gorunen = kayit.model.gorunenMetin(satir: satir, sutun: sutun),
              let araligi = (gorunen as NSString).range(of: sozcuk).location != NSNotFound
                ? (gorunen as NSString).range(of: sozcuk) : nil,
              let bas = LinuxTablolar.gorselKonumu(model: kayit.model, satir: satir, sutun: sutun,
                                                   gorunenKonum: araligi.location),
              let son = LinuxTablolar.gorselKonumu(model: kayit.model, satir: satir, sutun: sutun,
                                                   gorunenKonum: NSMaxRange(araligi)) else { return nil }
        return NSRange(location: kayit.aralik.location + bas,
                       length: max(0, son - bas))
    }

    private func araclar(_ pencere: LinuxPencere) -> LinuxDuzenlemeAraclari? {
        func ara(_ widget: UnsafeMutablePointer<GtkWidget>) -> UnsafeMutablePointer<GtkWidget>? {
            if g_type_check_instance_is_a(UnsafeMutableRawPointer(widget).assumingMemoryBound(to: GTypeInstance.self),
                                          g_type_from_name("GtkSearchBar")) != 0 { return widget }
            var cocuk = gtk_widget_get_first_child(widget)
            while let mevcut = cocuk {
                if let bulunan = ara(mevcut) { return bulunan }
                cocuk = gtk_widget_get_next_sibling(mevcut)
            }
            return nil
        }
        guard let cubuk = ara(pencere.pencere),
              let veri = g_object_get_data(UnsafeMutableRawPointer(cubuk).assumingMemoryBound(to: GObject.self),
                                           "nd-duzenleme-araclari") else { return nil }
        return Unmanaged<LinuxDuzenlemeAraclari>.fromOpaque(veri).takeUnretainedValue()
    }

    /// İşlem sonrası ortak denetim: geri al ilk metni, yinele sonucu, genişlik değişimi kaydı korur.
    private func ortakDenetim(_ pencere: LinuxPencere, _ editor: LinuxEditor, _ url: URL,
                              ilk: String, sonuc: String, en: Int32) throws {
        XCTAssertEqual(markdownMetniUret(editor.belge), sonuc)
        XCTAssertTrue(hedefeKadar(editor, ilk, ileri: false), "hepsi geri alınmalı")
        XCTAssertTrue(hedefeKadar(editor, sonuc, ileri: true), "hepsi yinelenmeli")
        boyutuDegistir(pencere, editor, en == 640 ? 1500 : 640)
        XCTAssertEqual(markdownMetniUret(editor.belge), sonuc, "genişlik değişimi kaydı değiştirmemeli")
        XCTAssertTrue(editor.simdiKaydet())
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), sonuc)
    }

    func testYapistirmaHucreyeIslenir() throws {
        try XCTSkipUnless(Self.gtkHazir, "GTK grafik ekranı yok.")
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NOTDEFTERI_KOK"]?.hasPrefix("/tmp/") == true,
                          "Bütünleşme testi sentetik NOTDEFTERI_KOK gerektirir.")
        for en in [640 as Int32, 1500] {
            let (pencere, editor, url) = try ac(icerik, en)
            defer {
                gtk_window_destroy(nd_window(pencere.pencere))
                try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
            }
            XCTAssertEqual(markdownMetniUret(editor.belge), icerik)
            guard let model = LinuxTablolar.kayitlar(editor: editor).first?.model,
                  let gorunenUzunluk = model.gorunenMetin(satir: 1, sutun: 1).map({ ($0 as NSString).length }),
                  let imlec = hucreKonumu(editor, satir: 1, sutun: 1, gorunen: gorunenUzunluk) else {
                XCTFail("hücre sonu bulunamadı"); continue
            }
            // Ctrl+V yolu: LinuxKatlama yapıştırması editor.aralikDegistir ile girer.
            editor.aralikDegistir(NSRange(location: imlec, length: 0),
                                  ile: NSAttributedString(string: "KALIN"))
            pompala()
            let md = markdownMetniUret(editor.belge)
            XCTAssertTrue(md.contains("taşmasıKALIN"), "yapıştırılan metin hücreye yazılmalı:\n\(md)")
            let satir = md.components(separatedBy: "\n").first { $0.contains("KALIN") } ?? ""
            XCTAssertTrue(satir.hasPrefix("| Tablo Hücre"), "satır yapısı bozulmamalı: \(satir)")
            let imlecSonra = LinuxMetinDonusumu.secim(editor.tampon)
            let hucreSonra = LinuxTablolar.kayitlar(editor: editor).first.flatMap {
                $0.model.hucreKonumu(gorselKonumu: imlecSonra.location - $0.aralik.location)
            }
            XCTAssertEqual(hucreSonra?.satir, 1)
            XCTAssertEqual(hucreSonra?.sutun, 1)
            try ortakDenetim(pencere, editor, url, ilk: icerik, sonuc: md, en: en)
        }
    }

    func testCokSatirliYapistirmaBrOlur() throws {
        try XCTSkipUnless(Self.gtkHazir, "GTK grafik ekranı yok.")
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NOTDEFTERI_KOK"]?.hasPrefix("/tmp/") == true,
                          "Bütünleşme testi sentetik NOTDEFTERI_KOK gerektirir.")
        for en in [640 as Int32, 1500] {
            let (pencere, editor, url) = try ac(icerik, en)
            defer {
                gtk_window_destroy(nd_window(pencere.pencere))
                try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
            }
            guard let imlec = hucreKonumu(editor, satir: 2, sutun: 1, gorunen: 0) else {
                XCTFail("hücre başı bulunamadı"); continue
            }
            editor.aralikDegistir(NSRange(location: imlec, length: 0),
                                  ile: NSAttributedString(string: "bir\niki | üç"))
            pompala()
            let md = markdownMetniUret(editor.belge)
            XCTAssertTrue(md.contains("bir<br>iki \\| üç"), "satır sonu <br> ve boru kaçışlı olmalı:\n\(md)")
            XCTAssertTrue(md.contains("| Punto Ölçekleme |"), "tablo yapısı bozulmamalı")
            try ortakDenetim(pencere, editor, url, ilk: icerik, sonuc: md, en: en)
        }
    }

    func testSilmeHucredeVeTabloTamaminda() throws {
        try XCTSkipUnless(Self.gtkHazir, "GTK grafik ekranı yok.")
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NOTDEFTERI_KOK"]?.hasPrefix("/tmp/") == true,
                          "Bütünleşme testi sentetik NOTDEFTERI_KOK gerektirir.")
        for en in [640 as Int32, 1500] {
            let (pencere, editor, url) = try ac(icerik, en)
            defer {
                gtk_window_destroy(nd_window(pencere.pencere))
                try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
            }
            guard let aralik = sozcukAraligi(editor, satir: 1, sutun: 1, sozcuk: "taşması") else {
                XCTFail("sözcük aralığı bulunamadı"); continue
            }
            editor.aralikDegistir(aralik, ile: NSAttributedString(string: ""))
            pompala()
            let silinmis = markdownMetniUret(editor.belge)
            XCTAssertFalse(silinmis.contains("taşması"), "silinen hücre metni kaybolmalı")
            XCTAssertTrue(hedefeKadar(editor, icerik, ileri: false))
            guard let tamTablo = LinuxTablolar.kayitlar(editor: editor).first?.aralik else {
                XCTFail("tablo aralığı bulunamadı"); continue
            }
            editor.aralikDegistir(tamTablo, ile: NSAttributedString(string: ""))
            pompala()
            let tablasiz = markdownMetniUret(editor.belge)
            XCTAssertFalse(tablasiz.contains("Özellik Adı"), "tablonun tamamı silinmeli")
            try ortakDenetim(pencere, editor, url, ilk: icerik, sonuc: tablasiz, en: en)
        }
    }

    func testBicimVeBaglantiHucreyeIslenir() throws {
        try XCTSkipUnless(Self.gtkHazir, "GTK grafik ekranı yok.")
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NOTDEFTERI_KOK"]?.hasPrefix("/tmp/") == true,
                          "Bütünleşme testi sentetik NOTDEFTERI_KOK gerektirir.")
        for en in [640 as Int32, 1500] {
            let (pencere, editor, url) = try ac(icerik, en)
            defer {
                gtk_window_destroy(nd_window(pencere.pencere))
                try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
            }
            guard let kalinAralik = sozcukAraligi(editor, satir: 1, sutun: 1, sozcuk: "daraldığında") else {
                XCTFail("kalın aralığı bulunamadı"); continue
            }
            LinuxMetinDonusumu.secimiAyarla(editor.tampon, kalinAralik)
            editor.satirIciBicimUygula(kKalinAnahtari, deger: true)
            // Seçim işaretler dışında aynı sözcükte kalmalı (işlem anında denetlenir).
            let secimSonra = LinuxMetinDonusumu.secim(editor.tampon)
            XCTAssertGreaterThan(secimSonra.length, 0, "biçim sonrası seçim korunmalı")
            let hucreSecim = LinuxTablolar.kayitlar(editor: editor).first.flatMap {
                $0.model.hucreKonumu(gorselKonumu: secimSonra.location - $0.aralik.location)
            }
            XCTAssertEqual(hucreSecim?.satir, 1)
            XCTAssertEqual(hucreSecim?.sutun, 1)
            pompala()
            XCTAssertTrue(markdownMetniUret(editor.belge).contains("**daraldığında**"),
                          "kalın işareti hücre kaynağına girmeli:\n\(markdownMetniUret(editor.belge))")
            // İkinci basış: görsel öznitelik düz olduğundan komut yine "aç" gönderir;
            // kaynaktaki işaret görüldüğü için biçim kapanır (Ctrl+B yolu).
            guard let kalinAralik2 = sozcukAraligi(editor, satir: 1, sutun: 1, sozcuk: "daraldığında") else {
                XCTFail("kalın aralığı (ikinci) bulunamadı"); continue
            }
            LinuxMetinDonusumu.secimiAyarla(editor.tampon, kalinAralik2)
            editor.satirIciBicimUygula(kKalinAnahtari, deger: true)
            pompala()
            XCTAssertFalse(markdownMetniUret(editor.belge).contains("**daraldığında**"),
                           "kalın kaldırılınca işareti de kalkmalı")
            guard let italikAralik = sozcukAraligi(editor, satir: 1, sutun: 1, sozcuk: "taşması") else {
                XCTFail("italik aralığı bulunamadı"); continue
            }
            LinuxMetinDonusumu.secimiAyarla(editor.tampon, italikAralik)
            editor.satirIciBicimUygula(kItalikAnahtari, deger: true)
            pompala()
            XCTAssertTrue(markdownMetniUret(editor.belge).contains("*taşması*"),
                          "italik işareti hücre kaynağına girmeli:\n\(markdownMetniUret(editor.belge))")
            guard let bagAralik = sozcukAraligi(editor, satir: 1, sutun: 2, sozcuk: "kilitlememeli") else {
                XCTFail("bağ aralığı bulunamadı"); continue
            }
            LinuxMetinDonusumu.secimiAyarla(editor.tampon, bagAralik)
            editor.satirIciBicimUygula(kBaglantiAnahtari, deger: URL(string: "https://ornek.com")!)
            pompala()
            let md = markdownMetniUret(editor.belge)
            XCTAssertTrue(md.contains("[kilitlememeli](https://ornek.com)"),
                          "bağlantı hücre kaynağına girmeli:\n\(md)")
            try ortakDenetim(pencere, editor, url, ilk: icerik, sonuc: md, en: en)
        }
    }

    func testBulDegistirHucreVeDisari() throws {
        try XCTSkipUnless(Self.gtkHazir, "GTK grafik ekranı yok.")
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NOTDEFTERI_KOK"]?.hasPrefix("/tmp/") == true,
                          "Bütünleşme testi sentetik NOTDEFTERI_KOK gerektirir.")
        let bulIcerik = icerik.replacingOccurrences(of: "sütunların sarılması", with: "kalın kalın")
        for en in [640 as Int32, 1500] {
            let (pencere, editor, url) = try ac(bulIcerik, en, bul: true)
            defer {
                gtk_window_destroy(nd_window(pencere.pencere))
                try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
            }
            guard let araclar = araclar(pencere) else { XCTFail("bul çubuğu bulunamadı"); continue }
            gtk_editable_set_text(OpaquePointer(araclar.bulGirisi), "kalın")
            gtk_editable_set_text(OpaquePointer(araclar.degistirGirisi), "ince")
            araclar.bulAc(degistir: true)
            pompala()
            araclar.bulDegistir(tumu: true)
            pompala(0.1)
            let md = markdownMetniUret(editor.belge)
            XCTAssertFalse(md.contains("kalın"), "tüm eşleşmeler değişmeli:\n\(md)")
            XCTAssertEqual(md.components(separatedBy: "ince").count - 1, 4,
                           "iki dışı + iki hücre içi eşleşme değişmeli:\n\(md)")
            XCTAssertTrue(md.contains("| Tablo Hücre"), "tablo yapısı bozulmamalı")
            // Sarılmış iki satıra bölünen eşleşme.
            gtk_editable_set_text(OpaquePointer(araclar.bulGirisi), "Punto Ölçekleme")
            gtk_editable_set_text(OpaquePointer(araclar.degistirGirisi), "Punto Ayarlama")
            araclar.bulDegistir(tumu: false)
            pompala(0.1)
            let md2 = markdownMetniUret(editor.belge)
            XCTAssertTrue(md2.contains("| Punto Ayarlama |"),
                          "bölünen eşleşme hücrede değişmeli:\n\(md2)")
            try ortakDenetim(pencere, editor, url, ilk: bulIcerik, sonuc: md2, en: en)
        }
    }

    func testBlokUygulaHucredeTabloyuBozmaz() throws {
        try XCTSkipUnless(Self.gtkHazir, "GTK grafik ekranı yok.")
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NOTDEFTERI_KOK"]?.hasPrefix("/tmp/") == true,
                          "Bütünleşme testi sentetik NOTDEFTERI_KOK gerektirir.")
        for en in [640 as Int32, 1500] {
            let (pencere, editor, url) = try ac(icerik, en)
            defer {
                gtk_window_destroy(nd_window(pencere.pencere))
                try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
            }
            guard let imlec = hucreKonumu(editor, satir: 1, sutun: 1, gorunen: 0) else {
                XCTFail("hücre başı bulunamadı"); continue
            }
            LinuxMetinDonusumu.secimiAyarla(editor.tampon, NSRange(location: imlec, length: 0))
            editor.blokUygula(.madde)
            pompala()
            let md = markdownMetniUret(editor.belge)
            XCTAssertTrue(md.contains("| Özellik Adı |"), "tablo başlığı korunmalı:\n\(md)")
            XCTAssertTrue(md.contains("daraldığında"), "hücre metni kaybolmamalı:\n\(md)")
            try ortakDenetim(pencere, editor, url, ilk: icerik, sonuc: md, en: en)
        }
    }

    /// Tümünü Değiştir tablo içini ve dışını birlikte değiştirse de tek geri almada döner.
    func testTumunuDegistirTekAdimdaGeriAlinir() throws {
        try XCTSkipUnless(Self.gtkHazir, "GTK grafik ekranı yok.")
        let metin = "Önce elma\n\n| A | B |\n| --- | --- |\n| elma armut | uzun bir elma açıklaması |\n\nSonra elma\n"
        for en in [480 as Int32, 1150] {
            let (pencere, editor, url) = try ac(metin, en, bul: true)
            defer { gtk_window_destroy(nd_window(pencere.pencere)); try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
            let araclar = try XCTUnwrap(araclar(pencere))
            gtk_editable_set_text(OpaquePointer(araclar.bulGirisi), "elma")
            gtk_editable_set_text(OpaquePointer(araclar.degistirGirisi), "kiraz")
            araclar.bulAc(degistir: true); pompala()
            araclar.bulDegistir(tumu: true); pompala(0.1)
            XCTAssertEqual(markdownMetniUret(editor.belge), metin.replacingOccurrences(of: "elma", with: "kiraz"))
            editor.geriAlIstendi(ileri: false); pompala(0.1)
            XCTAssertEqual(markdownMetniUret(editor.belge), metin, "tek geri alma başlangıca dönmeli")
            editor.geriAlIstendi(ileri: true); pompala(0.1)
            XCTAssertEqual(markdownMetniUret(editor.belge), metin.replacingOccurrences(of: "elma", with: "kiraz"))
        }
    }

    /// Hücreler arası seçime yapıştırma, seçilmemiş sarılmış satırları silmemeli; tablo aynen kalır.
    func testHucrelerArasiSecimeYapistirmaTabloyuDegistirmez() throws {
        try XCTSkipUnless(Self.gtkHazir, "GTK grafik ekranı yok.")
        for en in [640 as Int32, 1500] {
            let (pencere, editor, url) = try ac(icerik, en)
            defer { gtk_window_destroy(nd_window(pencere.pencere)); try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
            let bas = try XCTUnwrap(hucreKonumu(editor, satir: 1, sutun: 0, gorunen: 2))
            let son = try XCTUnwrap(hucreKonumu(editor, satir: 1, sutun: 1, gorunen: 3))
            editor.aralikDegistir(NSRange(location: bas, length: son - bas), ile: NSAttributedString(string: "YENİ")); pompala()
            XCTAssertEqual(markdownMetniUret(editor.belge), icerik)
            XCTAssertFalse(editor.belge.string.contains("YENİ"), "ekranda görünüp kaydedilmeyen metin olmamalı")
        }
    }

    /// Boş hücre, `<br>` ve gerçek `│` içeren hücrelerde eklenen metin kaybolmaz; kayıt engellenmez.
    func testSiraDisiHucrelereEklenenMetinKaydedilir() throws {
        try XCTSkipUnless(Self.gtkHazir, "GTK grafik ekranı yok.")
        let durumlar: [(String, Int, Int, Int)] = [
            ("| A | B |\n| --- | --- |\n|  | dolu |\n", 1, 0, 0),
            ("| A | B |\n| --- | --- |\n| ilk<br>ikinci | x |\n", 1, 0, 9), ("| A | B |\n| --- | --- |\n| sol │ sağ | x |\n", 1, 0, 2)]
        for en in [480 as Int32, 1150] { for (tablo, satir, sutun, gorunen) in durumlar {
            let metin = "Önce\n\n" + tablo + "\nSonra\n"
            let (pencere, editor, url) = try ac(metin, en)
            defer { gtk_window_destroy(nd_window(pencere.pencere)); try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
            let konum = try XCTUnwrap(hucreKonumu(editor, satir: satir, sutun: sutun, gorunen: gorunen), tablo)
            editor.aralikDegistir(NSRange(location: konum, length: 0), ile: NSAttributedString(string: "QZ")); pompala()
            XCTAssertTrue(editor.simdiKaydet(), tablo)
            let dosya = try String(contentsOf: url, encoding: .utf8)
            XCTAssertEqual(dosya.replacingOccurrences(of: "QZ", with: ""), metin, "yalnız eklenen metin farklı olmalı")
            XCTAssertEqual(dosya.components(separatedBy: "QZ").count, 2, dosya)
            editor.geriAlIstendi(ileri: false); pompala()
            XCTAssertEqual(markdownMetniUret(editor.belge), metin)
        } }
    }
}
