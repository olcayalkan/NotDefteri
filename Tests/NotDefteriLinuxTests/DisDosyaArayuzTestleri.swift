import XCTest
import CGtk
import Foundation
import NotDefteriCekirdek
@testable import NotDefteriLinux

/// Notlar klasörü dışındaki dosyanın gerçek pencerede açılması, düzenlenmesi ve kaydı; sonuç diskteki baytlardan okunur.
final class DisDosyaArayuzTestleri: XCTestCase {
    private var temizlik: [() -> Void] = []
    private var klasor: URL!

    override func setUpWithError() throws {
        try XCTSkipUnless(GrafikTestOrtami.hazir, "GTK grafik ekranı yok.")
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NOTDEFTERI_KOK"]?.hasPrefix("/tmp/") == true,
                          "Bütünleşme testi sentetik NOTDEFTERI_KOK gerektirir.")
        // Foundation zamanlayıcısı bu döngüde hemen tetikleniyor; kayıtlar testte elle istenir.
        let eski = Platform.zamanlayici
        Platform.zamanlayici = { _, _ in {} }
        temizlik.append { Platform.zamanlayici = eski }
        klasor = FileManager.default.temporaryDirectory.appendingPathComponent("nd-dis-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: klasor, withIntermediateDirectories: true)
    }

    override func tearDown() {
        temizlik.reversed().forEach { $0() }
        temizlik = []
        if let klasor { try? FileManager.default.removeItem(at: klasor) }
    }

    private func olaylariIsle() {
        for _ in 0..<4 {
            while g_main_context_iteration(nil, 0) != 0 {}
            RunLoop.current.run(until: Date().addingTimeInterval(0.001))
        }
    }

    private func pencereKur() throws -> (LinuxPencere, LinuxEditor) {
        let kimlik = "org.notdefteri.DisDosya.t" + UUID().uuidString.replacingOccurrences(of: "-", with: "")
        let uygulama = try XCTUnwrap(gtk_application_new(kimlik, GApplicationFlags(rawValue: 1 << 5)))
        XCTAssertNotEqual(g_application_register(UnsafeMutableRawPointer(uygulama).assumingMemoryBound(to: GApplication.self), nil, nil), 0)
        let pencere = LinuxPencere(uygulama: uygulama)
        let editor = LinuxEditor(pencere: pencere)
        pencere.editor = editor
        LinuxGorseller.kur(pencere: pencere, editor: editor)
        LinuxTablolar.kur(editor: editor)
        LinuxKodVeUyari.kur(pencere: pencere, editor: editor)
        LinuxKatlama.kur(pencere: pencere, editor: editor)
        temizlik.append {
            gtk_window_destroy(nd_window(pencere.pencere))
            g_object_unref(UnsafeMutableRawPointer(uygulama))
        }
        return (pencere, editor)
    }

    private func dosya(_ ad: String, _ baytlar: Data) throws -> URL {
        let url = klasor.appendingPathComponent(ad)
        try baytlar.write(to: url)
        return url
    }

    private func ac(_ url: URL) throws -> (LinuxPencere, LinuxEditor) {
        let (pencere, editor) = try pencereKur()
        var acildi = false
        editor.dosyaAc(url) { acildi = $0 }
        olaylariIsle()
        XCTAssertTrue(acildi)
        gtk_window_present(nd_window(pencere.pencere))
        olaylariIsle()
        return (pencere, editor)
    }

    private func hamaYaz(_ editor: LinuxEditor, _ metin: String, konum: Int32) {
        editor.hamMetin.imlec = konum
        gtk_text_buffer_insert_at_cursor(gtk_text_view_get_buffer(UnsafeMutableRawPointer(editor.hamMetin.metinGorunumu)
            .assumingMemoryBound(to: GtkTextView.self)), metin, -1)
        olaylariIsle()
    }

    private func kimlik(_ url: URL) throws -> (inode: UInt64, tarih: Date) {
        let o = try FileManager.default.attributesOfItem(atPath: url.path)
        return (try XCTUnwrap(o[.systemFileNumber] as? UInt64), try XCTUnwrap(o[.modificationDate] as? Date))
    }

    private func dizinIcerigi(_ url: URL) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: url.path).sorted()
    }

    func testDuzMetinYorumlanmazVeDegismedenYazilmaz() throws {
        let baytlar = Data("# başlık değil\r\n* a |  b\r\n\tsekme\r\n\r\n\r\n".utf8)
        let url = try dosya("not.txt", baytlar)
        let once = try kimlik(url)
        let (_, editor) = try ac(url)
        XCTAssertTrue(editor.hamGorunumEtkin)
        XCTAssertFalse(editor.editorEtkin)
        XCTAssertNil(editor.notURL)
        XCTAssertEqual(editor.hamMetin.metin, "# başlık değil\n* a |  b\n\tsekme\n\n\n")
        XCTAssertTrue(editor.simdiKaydet())
        XCTAssertEqual(try Data(contentsOf: url), baytlar)
        XCTAssertEqual(try kimlik(url).inode, once.inode)
        XCTAssertEqual(try kimlik(url).tarih, once.tarih)
    }

    func testHamdaTekHarfYalnizOHarfiDegistirir() throws {
        for (onEk, son) in [([UInt8](), "\r\n"), ([0xEF, 0xBB, 0xBF], "\n"), ([], "\n"), ([0xEF, 0xBB, 0xBF], "\r\n")] {
            let url = try dosya("a.txt", Data(onEk) + Data("bir\(son)iki\(son)".utf8))
            let (_, editor) = try ac(url)
            hamaYaz(editor, "X", konum: 5)
            XCTAssertTrue(editor.simdiKaydet())
            XCTAssertEqual(try Data(contentsOf: url), Data(onEk) + Data("bir\(son)iXki\(son)".utf8))
        }
    }

    func testBicimliTekHarfDosyaninYaziminiKorur() throws {
        let url = try dosya("a.md", Data("Baslik\r\n======\r\n\r\n* bir __kalin__ *egik* son\r\n* iki\r\n\r\n1) sira\r\n".utf8))
        let (_, editor) = try ac(url)
        XCTAssertTrue(editor.editorEtkin)
        let konum = (editor.belge.string as NSString).range(of: "bir").location + 1
        LinuxMetinDonusumu.secimiAyarla(editor.tampon, NSRange(location: konum, length: 0))
        gtk_text_buffer_insert_interactive_at_cursor(editor.tampon, "X", -1, 1)
        olaylariIsle()
        XCTAssertTrue(editor.simdiKaydet())
        XCTAssertEqual(String(decoding: try Data(contentsOf: url), as: UTF8.self),
                       "Baslik\r\n======\r\n\r\n* bXir __kalin__ *egik* son\r\n* iki\r\n\r\n1) sira\r\n")
    }

    func testGorunumDegistirmekDosyayaDokunmaz() throws {
        let baytlar = Data("# Bir\n\n* a\n+ b\n\n| x|y |\n|--|:-:|\n| 1|2 |\n\nson  \n".utf8)
        let url = try dosya("a.md", baytlar)
        let once = try kimlik(url)
        let (_, editor) = try ac(url)
        for _ in 0..<3 {
            editor.gorunumuDegistir(); olaylariIsle()
            XCTAssertTrue(editor.hamGorunumEtkin)
            XCTAssertEqual(Data(editor.hamMetin.metin.utf8), baytlar)
            editor.gorunumuDegistir(); olaylariIsle()
            XCTAssertTrue(editor.editorEtkin)
        }
        XCTAssertFalse(editor.kaydedilmemisDegisiklikVar)
        XCTAssertTrue(editor.simdiKaydet())
        XCTAssertEqual(try Data(contentsOf: url), baytlar)
        XCTAssertEqual(try kimlik(url).inode, once.inode)
    }

    func testHamdaYazilanBicimliyeGecinceKaybolmaz() throws {
        let url = try dosya("a.md", Data("bir\n\n* iki\n".utf8))
        let (_, editor) = try ac(url)
        editor.gorunumuDegistir(); olaylariIsle()
        hamaYaz(editor, "# ", konum: 0)
        editor.gorunumuDegistir(); olaylariIsle()
        XCTAssertTrue(editor.kaydedilmemisDegisiklikVar)
        XCTAssertNotNil(editor.belge.attribute(kBaslikSeviyesiAnahtari, at: 0, effectiveRange: nil))
        XCTAssertEqual(try Data(contentsOf: url), Data("bir\n\n* iki\n".utf8))
        XCTAssertTrue(editor.simdiKaydet())
        XCTAssertEqual(try Data(contentsOf: url), Data("# bir\n\n* iki\n".utf8))
    }

    func testDisDegisiklikSessizceEzilmez() throws {
        let url = try dosya("a.txt", Data("bir\n".utf8))
        let (_, editor) = try ac(url)
        hamaYaz(editor, "X", konum: 0)
        try Data("disaridan\n".utf8).write(to: url)
        XCTAssertFalse(editor.simdiKaydet())
        XCTAssertEqual(try Data(contentsOf: url), Data("disaridan\n".utf8))
        XCTAssertTrue(editor.kaydedilmemisDegisiklikVar)
        XCTAssertEqual(editor.hamMetin.metin, "Xbir\n")
        XCTAssertEqual(editor.disDosyayiKaydet(url, bildir: false, onaylananDis: Data("disaridan\n".utf8)), .yazildi)
        XCTAssertEqual(try Data(contentsOf: url), Data("Xbir\n".utf8))
    }

    func testDuzenlemeYokkenDisSurumYuklenir() throws {
        for ad in ["a.txt", "a.md"] {
            let url = try dosya(ad, Data("bir\r\n".utf8))
            let (_, editor) = try ac(url)
            try Data("yeni hali\n".utf8).write(to: url)
            editor.diskleEsitle(); olaylariIsle()
            XCTAssertEqual(ad.hasSuffix("txt") ? editor.hamMetin.metin : editor.belge.string, "yeni hali\n")
            XCTAssertFalse(editor.kaydedilmemisDegisiklikVar)
        }
    }

    func testSilinenDosyaKendiligindenOlusmaz() throws {
        let url = try dosya("a.txt", Data("bir\n".utf8))
        let (_, editor) = try ac(url)
        hamaYaz(editor, "X", konum: 0)
        try FileManager.default.removeItem(at: url)
        XCTAssertFalse(editor.simdiKaydet())
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
        XCTAssertEqual(editor.disDosyayiKaydet(url, bildir: false, yenidenOlustur: true), .yazildi)
        XCTAssertEqual(try Data(contentsOf: url), Data("Xbir\n".utf8))
    }

    func testIzinVeSembolikBagKorunur() throws {
        let asil = try dosya("asil.txt", Data("bir\n".utf8))
        try FileManager.default.setAttributes([.posixPermissions: 0o640], ofItemAtPath: asil.path)
        let bag = klasor.appendingPathComponent("bag.txt")
        try FileManager.default.createSymbolicLink(at: bag, withDestinationURL: asil)
        let (_, editor) = try ac(bag)
        hamaYaz(editor, "X", konum: 0)
        XCTAssertTrue(editor.simdiKaydet())
        XCTAssertEqual(try Data(contentsOf: asil), Data("Xbir\n".utf8))
        XCTAssertEqual(try FileManager.default.destinationOfSymbolicLink(atPath: bag.path), asil.path)
        XCTAssertEqual(try FileManager.default.attributesOfItem(atPath: asil.path)[.posixPermissions] as? Int, 0o640)
    }

    func testKopukSembolikBagYenidenOlusturulur() throws {
        for goreli in [false, true] {
            let ad = goreli ? "goreli" : "mutlak"
            let asil = try dosya("asil-\(ad).txt", Data("bir\n".utf8))
            let bag = klasor.appendingPathComponent("bag-\(ad).txt")
            if goreli {
                try FileManager.default.createSymbolicLink(atPath: bag.path, withDestinationPath: asil.lastPathComponent)
            } else {
                try FileManager.default.createSymbolicLink(at: bag, withDestinationURL: asil)
            }
            let (_, editor) = try ac(bag)
            hamaYaz(editor, "X", konum: 0)
            try FileManager.default.removeItem(at: asil)
            XCTAssertFalse(editor.simdiKaydet(), "kopuk bağda kayıt başarısız olmalı: \(ad)")
            XCTAssertFalse(FileManager.default.fileExists(atPath: asil.path), "hedef oluşmamalı: \(ad)")
            XCTAssertEqual(editor.disDosyayiKaydet(bag, bildir: false, yenidenOlustur: true), .yazildi, ad)
            XCTAssertEqual(try Data(contentsOf: asil), Data("Xbir\n".utf8), ad)
            XCTAssertEqual(try FileManager.default.destinationOfSymbolicLink(atPath: bag.path),
                           goreli ? asil.lastPathComponent : asil.path, ad)
        }
    }

    func testDisDosyaUstbilgiVeGecmisYazmaz() throws {
        let url = try dosya("dis.md", Data("# Başlık\n\nmetin\n".utf8))
        let (_, editor) = try ac(url)
        XCTAssertTrue(editor.editorEtkin)
        let kok = notlarKlasoru()

        let konum = (editor.belge.string as NSString).range(of: "metin").location
        LinuxMetinDonusumu.secimiAyarla(editor.tampon, NSRange(location: konum, length: 0))
        gtk_text_buffer_insert_interactive_at_cursor(editor.tampon, "X", -1, 1)
        olaylariIsle()
        let onceKlasor = try dizinIcerigi(klasor), onceKok = try dizinIcerigi(kok)
        XCTAssertTrue(editor.simdiKaydet())
        let bicimli = try String(decoding: Data(contentsOf: url), as: UTF8.self)
        XCTAssertEqual(bicimli, "# Başlık\n\nXmetin\n")
        XCTAssertFalse(bicimli.hasPrefix("---"))
        XCTAssertEqual(try dizinIcerigi(klasor), onceKlasor)
        XCTAssertEqual(try dizinIcerigi(kok), onceKok)
        XCTAssertFalse(FileManager.default.fileExists(atPath: klasor.appendingPathComponent(".gecmis").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: kok.appendingPathComponent(".gecmis").path))

        editor.gorunumuDegistir(); olaylariIsle()
        XCTAssertTrue(editor.hamGorunumEtkin)
        let hamKonum = (editor.hamMetin.metin as NSString).range(of: "metin").location
        hamaYaz(editor, "Y", konum: Int32(hamKonum))
        let onceKlasor2 = try dizinIcerigi(klasor), onceKok2 = try dizinIcerigi(kok)
        XCTAssertTrue(editor.simdiKaydet())
        let ham = try String(decoding: Data(contentsOf: url), as: UTF8.self)
        XCTAssertEqual(ham, "# Başlık\n\nXYmetin\n")
        XCTAssertFalse(ham.hasPrefix("---"))
        XCTAssertEqual(try dizinIcerigi(klasor), onceKlasor2)
        XCTAssertEqual(try dizinIcerigi(kok), onceKok2)
    }

    func testDisDosyaUstbilgisiBaytBaytKorunur() throws {
        let ustbilgi = "---\nbaslik: x\n---\n"
        let url = try dosya("baslikli.md", Data((ustbilgi + "# B\n").utf8))
        let (_, editor) = try ac(url)
        XCTAssertTrue(editor.editorEtkin)
        let konum = (editor.belge.string as NSString).range(of: "B").location
        LinuxMetinDonusumu.secimiAyarla(editor.tampon, NSRange(location: konum + 1, length: 0))
        gtk_text_buffer_insert_interactive_at_cursor(editor.tampon, "X", -1, 1)
        olaylariIsle()
        XCTAssertTrue(editor.simdiKaydet())
        let veri = try Data(contentsOf: url)
        let ust = Data(ustbilgi.utf8)
        XCTAssertEqual(Data(veri.prefix(ust.count)), ust)
        XCTAssertEqual(String(decoding: veri, as: UTF8.self), ustbilgi + "# BX\n")
    }

    func testYazilamayanDosyaBildirilirMetinKalir() throws {
        try XCTSkipIf(getuid() == 0, "root salt okunur dosyaya yazabilir.")
        let url = try dosya("a.txt", Data("bir\n".utf8))
        try FileManager.default.setAttributes([.posixPermissions: 0o444], ofItemAtPath: url.path)
        let (_, editor) = try ac(url)
        hamaYaz(editor, "X", konum: 0)
        guard case .hata = editor.simdiKaydetSonucu() else { return XCTFail("Salt okunur dosyada hata beklenirdi") }
        XCTAssertEqual(try Data(contentsOf: url), Data("bir\n".utf8))
        XCTAssertEqual(editor.hamMetin.metin, "Xbir\n")
        XCTAssertTrue(editor.kaydedilmemisDegisiklikVar)
    }

    /// Ana Sayfa geçişi sıradayken istenen dosya düşüyordu (soğuk açılışta varsayılan durum).
    func testAnaSayfaGecisiDosyayiDusurmez() throws {
        let url = try dosya("a.txt", Data("bir\n".utf8))
        let (pencere, editor) = try pencereKur()
        pencere.icerigiGoster(anaSayfa: true)
        var acildi = false
        editor.dosyaAc(url) { acildi = $0 }
        olaylariIsle()
        XCTAssertTrue(acildi)
        XCTAssertTrue(editor.hamGorunumEtkin)
    }

    func testNotaDonunceDisDosyaKapanir() throws {
        let url = try dosya("a.txt", Data("bir\n".utf8))
        let (_, editor) = try ac(url)
        hamaYaz(editor, "X", konum: 0)
        let sayfa = notlarKlasoru().appendingPathComponent("DisTest-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: sayfa, withIntermediateDirectories: true)
        temizlik.append { try? FileManager.default.removeItem(at: sayfa) }
        let not = sayfa.appendingPathComponent("index.md")
        try Data("not\n".utf8).write(to: not)
        editor.dosyaAc(not); olaylariIsle()
        XCTAssertEqual(editor.notURL, not)
        XCTAssertNil(editor.disOturum)
        XCTAssertTrue(editor.editorEtkin)
        XCTAssertEqual(try Data(contentsOf: url), Data("Xbir\n".utf8))
        XCTAssertEqual(try Data(contentsOf: not), Data("not\n".utf8))
    }

    func testYapistirilanSatirSonuVeOzelKarakterlerKorunur() throws {
        let ozel = "a\u{FFFC}b\u{2029}c\u{2028}d\u{0C}e\tf\u{FEFF}g"
        let url = try dosya("a.txt", Data("bir\r\n\(ozel)\r\n".utf8))
        let (_, editor) = try ac(url)
        hamaYaz(editor, "x\r\ny\r\n", konum: 0)
        XCTAssertTrue(editor.simdiKaydet())
        XCTAssertEqual(try Data(contentsOf: url), Data("x\r\ny\r\nbir\r\n\(ozel)\r\n".utf8))
        editor.geriAlIstendi(ileri: false); olaylariIsle()
        XCTAssertTrue(editor.simdiKaydet())
        XCTAssertEqual(try Data(contentsOf: url), Data("bir\r\n\(ozel)\r\n".utf8))
    }

    /// Açık soru yanıtlanmadan otomatik kayıt ve kapanış dosyaya dokunmaz; onay gelince bizimki yazılır.
    func testSoruAcikkenOtomatikKayitBekler() throws {
        let url = try dosya("a.txt", Data("bir\n".utf8))
        let (_, editor) = try ac(url)
        hamaYaz(editor, "X", konum: 0)
        try Data("dis\n".utf8).write(to: url)
        editor.otomatikKaydet(); olaylariIsle()
        XCTAssertTrue(editor.diyalogAcik)
        try Data("bir\n".utf8).write(to: url) // Dış değişiklik geri alındı; soru hâlâ açık.
        editor.otomatikKaydet(); olaylariIsle()
        XCTAssertEqual(try Data(contentsOf: url), Data("bir\n".utf8))
        XCTAssertTrue(editor.kaydedilmemisDegisiklikVar)
    }

    func testDisDosyaNotIslerineKapali() throws {
        let url = try dosya("a.md", Data("[[Baska]] metin\n".utf8))
        let (_, editor) = try ac(url)
        editor.baglariYenidenYaz(["Baska": "Yeni"]); olaylariIsle()
        XCTAssertFalse(editor.kaydedilmemisDegisiklikVar)
        XCTAssertEqual(editor.belgeKlasoru?.path, klasor.resolvingSymlinksInPath().path)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: klasor.path), ["a.md"])
    }

    func testIkiliDosyaAcilmazAcikBelgeKalir() throws {
        let url = try dosya("a.txt", Data("bir\n".utf8)), ikili = try dosya("b.txt", Data([1, 0, 2]))
        let (_, editor) = try ac(url)
        var sonuc = true
        editor.dosyaAc(ikili) { sonuc = $0 }
        olaylariIsle()
        XCTAssertFalse(sonuc)
        XCTAssertEqual(editor.acikURL, url)
        XCTAssertEqual(try Data(contentsOf: ikili), Data([1, 0, 2]))
    }

    // MARK: İkinci inceleme bulguları

    /// `..` çekirdekteki gibi bağ çözüldükten sonra uygulanmalı; sözlüksel indirgeme başka dosyayı ezerdi.
    func testBagliKlasordekiGoreliBagDogruDosyayaYazar() throws {
        let fm = FileManager.default
        let derin = klasor.appendingPathComponent("gercek/a/b")
        try fm.createDirectory(at: derin, withIntermediateDirectories: true)
        let hedef = klasor.appendingPathComponent("gercek/a/hedef.txt"), yanlis = klasor.appendingPathComponent("hedef.txt")
        let bag = klasor.appendingPathComponent("bagk")
        try fm.createSymbolicLink(atPath: bag.path, withDestinationPath: derin.path)
        try fm.createSymbolicLink(atPath: derin.appendingPathComponent("not.txt").path, withDestinationPath: "../hedef.txt")
        for kopuk in [false, true] {
            try Data("yanlis".utf8).write(to: yanlis)
            if kopuk { try? fm.removeItem(at: hedef) } else { try Data("asil".utf8).write(to: hedef) }
            try DisDosyaYazici.yaz(Data("yeni".utf8), bag.appendingPathComponent("not.txt"))
            XCTAssertEqual(try String(contentsOf: yanlis, encoding: .utf8), "yanlis", "kopuk: \(kopuk)")
            XCTAssertEqual(try? String(contentsOf: hedef, encoding: .utf8), "yeni", "kopuk: \(kopuk)")
            XCTAssertEqual(try fm.destinationOfSymbolicLink(atPath: derin.appendingPathComponent("not.txt").path), "../hedef.txt")
        }
    }

    func testTemizDosyaSilininceKaydetKomutuSorar() throws {
        let url = try dosya("a.txt", Data("metin\n".utf8))
        let (_, editor) = try ac(url)
        try FileManager.default.removeItem(at: url)
        editor.diskleEsitle(); olaylariIsle()
        XCTAssertFalse(editor.diyalogAcik) // Kendiliğinden sorulmaz.
        editor.disDosyaKaydetKomutu(url); olaylariIsle()
        XCTAssertTrue(editor.diyalogAcik)
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }

    /// Görünür modal pencerelerin yanıt düğmesine basar (1'den başlayan sıra).
    private func modallar() -> [UnsafeMutableRawPointer] {
        let liste = gtk_window_get_toplevels()!
        return (0..<g_list_model_get_n_items(liste)).compactMap { sira in
            guard let oge = g_list_model_get_item(liste, sira) else { return nil }
            g_object_unref(oge)
            let modal = gtk_window_get_modal(oge.assumingMemoryBound(to: GtkWindow.self)) != 0
            return modal && gtk_widget_get_visible(oge.assumingMemoryBound(to: GtkWidget.self)) != 0 ? oge : nil
        }
    }

    private func yanitla(_ sira: Int32) throws {
        gtk_dialog_response(try XCTUnwrap(modallar().last).assumingMemoryBound(to: GtkDialog.self), sira)
        olaylariIsle()
    }

    func testModalPencereAcikkenDosyaAcmaBekler() throws {
        let a = try dosya("a.txt", Data("a\n".utf8)), b = try dosya("b.txt", Data("b\n".utf8))
        let (pencere, editor) = try ac(a)
        var kapandi = false
        LinuxDiyalog.bilgi(ust: pencere.pencere, baslik: "Başka pencere", aciklama: "") { kapandi = true }
        var sonuclar: [Bool] = []
        editor.dosyaAc(b) { sonuclar.append($0) }
        olaylariIsle()
        XCTAssertEqual(editor.mevcutURL, a)
        XCTAssertEqual(sonuclar, [])
        try yanitla(1)
        XCTAssertTrue(kapandi)
        XCTAssertEqual(editor.mevcutURL, b)
        XCTAssertEqual(sonuclar, [true])
    }

    func testAcilmayanDosyaBildirimiDiyalogArkasindaDusmez() throws {
        let a = try dosya("a.txt", Data("a\n".utf8)), b = try dosya("b.txt", Data("b\n".utf8))
        let (_, editor) = try ac(a)
        XCTAssertTrue(editor.diyalog("Açık soru", "", dugmeler: ["Tamam"]) { _ in })
        editor.dosyalariAc([a, b]); olaylariIsle()
        XCTAssertEqual(modallar().count, 1)
        try yanitla(1)
        XCTAssertEqual(modallar().count, 1) // "Yalnızca ilk dosya açıldı"
        XCTAssertTrue(editor.diyalogAcik)
        try yanitla(1)
        XCTAssertEqual(modallar().count, 0)
        XCTAssertEqual(editor.mevcutURL, a)
    }

    func testIptalEdilenAcmaYinelenmez() throws {
        let a = try dosya("a.txt", Data("a\n".utf8)), b = try dosya("b.txt", Data("b\n".utf8))
        let (_, editor) = try ac(a)
        hamaYaz(editor, "X", konum: 0)
        try Data("dis\n".utf8).write(to: a) // Kayıt çatışır, "Kaydetmeden devam?" sorulur.
        var sonuclar: [Bool] = []
        editor.dosyaAc(b) { sonuclar.append($0) }
        olaylariIsle()
        XCTAssertTrue(editor.diyalogAcik)
        hamaYaz(editor, "Y", konum: 0) // Soru açıkken nesil artar.
        try yanitla(1)
        XCTAssertEqual(sonuclar, [false])
        XCTAssertEqual(modallar().count, 0)
        XCTAssertEqual(editor.mevcutURL, a)
        XCTAssertEqual(try Data(contentsOf: a), Data("dis\n".utf8))
    }

    func testBosDosyadaGeriAlOncekiDosyayiGetirmez() throws {
        let a = try dosya("a.txt", Data("gizli".utf8)), b = try dosya("b.txt", Data())
        let (_, editor) = try ac(a)
        let t = gtk_text_view_get_buffer(UnsafeMutableRawPointer(editor.hamMetin.metinGorunumu).assumingMemoryBound(to: GtkTextView.self))!
        var bas = GtkTextIter(), son = GtkTextIter()
        gtk_text_buffer_get_bounds(t, &bas, &son)
        gtk_text_buffer_delete_interactive(t, &bas, &son, 1); olaylariIsle()
        editor.dosyaAc(b); olaylariIsle()
        XCTAssertEqual(editor.mevcutURL, b)
        editor.hamMetin.geriAl(ileri: false); olaylariIsle()
        XCTAssertEqual(editor.hamMetin.metin, "")
    }

    /// Tablo taraması büyük tablosuz notta açılışı ve her düzenlemeyi saniyelerce durduruyordu.
    func testTabloTaramasiBuyukMetindeHizliVeDogru() {
        let buyuk = String(repeating: "## Bölüm\n\nalfa beta ç 😀\n", count: 40_000)
        let bas = Date()
        XCTAssertFalse(LinuxTablolar.tabloOlabilirMi(buyuk))
        XCTAssertTrue(LinuxTablolar.tabloOlabilirMi(buyuk + "┌─┐"))
        XCTAssertLessThan(Date().timeIntervalSince(bas), 1)
        XCTAssertFalse(LinuxTablolar.tabloOlabilirMi(""))
        XCTAssertFalse(LinuxTablolar.tabloOlabilirMi("│ ─"))
        for metin in ["┌", "a┌", "┐┌", "’—┌"] { XCTAssertTrue(LinuxTablolar.tabloOlabilirMi(metin), metin) }
        for metin in ["a", "ab", "┐", "┐└", "’"] { XCTAssertFalse(LinuxTablolar.tabloOlabilirMi(metin), metin) }
        XCTAssertTrue(LinuxTablolar.tabloOlabilirMi(NSMutableString(string: "a┌b") as String))
    }

    /// Her tuş ve görünüm geçişi panelin bütün satırlarını yeniden kuruyordu.
    func testIcindekilerYalnizDegisenSatiriKurar() throws {
        let a = try dosya("a.md", Data("giriş\n\n# Bir\n\nmetin\n\n## İki\n\n# Üç\n".utf8))
        let (pencere, editor) = try ac(a)
        let panel = LinuxIcindekiler(pencere: pencere, editor: editor)
        var bekleyen: [() -> Void] = []
        Platform.zamanlayici = { _, eylem in bekleyen.append(eylem); return {} }
        func denetle(_ adlar: [String], satir: UInt = #line) {
            let d = panel.satirDokumu, ns = editor.belgeMetni as NSString
            XCTAssertEqual(d.map(\.ad), adlar, line: satir)
            for s in d { XCTAssertTrue(s.konum >= 0 && s.konum < ns.length && ns.substring(from: s.konum).hasPrefix(s.ad), s.ad, line: satir) }
        }
        func yazVeBekle(_ konum: Int, _ metin: String, sil: Int = 0) {
            LinuxMetinDonusumu.secimiAyarla(editor.tampon, NSRange(location: konum, length: sil))
            if sil > 0 { gtk_text_buffer_delete_selection(editor.tampon, 1, 1) }
            if !metin.isEmpty { gtk_text_buffer_insert_interactive_at_cursor(editor.tampon, metin, -1, 1) }
            olaylariIsle()
            let isler = bekleyen; bekleyen = []
            for eylem in isler { eylem() }
            olaylariIsle()
        }
        denetle(["Bir", "İki", "Üç"])
        let ilk = panel.satirDokumu.map(\.oge)
        yazVeBekle(0, "X")
        denetle(["Bir", "İki", "Üç"])
        XCTAssertEqual(panel.satirDokumu.map(\.oge), ilk)
        editor.gorunumuDegistir(); olaylariIsle(); editor.gorunumuDegistir(); olaylariIsle()
        denetle(["Bir", "İki", "Üç"])
        XCTAssertEqual(panel.satirDokumu.map(\.oge), ilk)
        yazVeBekle((editor.belgeMetni as NSString).range(of: "İki").location + 3, "nci")
        denetle(["Bir", "İkinci", "Üç"])
        XCTAssertEqual(panel.satirDokumu.first?.oge, ilk[0])
        XCTAssertEqual(panel.satirDokumu.last?.oge, ilk[2])
        let yer = (editor.belgeMetni as NSString).range(of: "İkinci\n")
        yazVeBekle(yer.location, "", sil: yer.length)
        denetle(["Bir", "Üç"])
        let b = try dosya("b.md", Data("# Başka\n\n# Üç\n".utf8))
        editor.dosyaAc(b); olaylariIsle()
        denetle(["Başka", "Üç"])
    }

    /// Metin alanındaki katlama oklarını sayar (görünür ya da gizli).
    private func okSayisi(_ bilesen: UnsafeMutablePointer<GtkWidget>) -> Int {
        var sayi = gtk_widget_has_css_class(bilesen, "nd-katlama-oku") != 0 ? 1 : 0
        var cocuk = gtk_widget_get_first_child(bilesen)
        while let c = cocuk { sayi += okSayisi(c); cocuk = gtk_widget_get_next_sibling(c) }
        return sayi
    }

    /// Yükleme sonrası ölçülmemiş satırlar 0 yükseklikte: bütün başlıklar görünür sayılıp her birine ok üretiliyor,
    /// biçimli görünüme her dönüş bu okları tek tek taşıdığı için pencere donuyordu (#86).
    func testKatlamaOklariEkranaSigacakKadarUretilir() throws {
        let url = try dosya("buyuk.md", Data((0..<1500).map { "## Bölüm \($0)\n\nSatır \($0)\n\n" }.joined().utf8))
        let (_, editor) = try ac(url)
        func kareleriBekle() {
            let son = Date().addingTimeInterval(1.5)
            while Date() < son { olaylariIsle() }
        }
        kareleriBekle()
        editor.gorunumuDegistir(); kareleriBekle()
        editor.gorunumuDegistir()
        XCTAssertTrue(editor.editorEtkin)
        // Büyük dosyada kare, satır ölçümünden önce geliyor; aynı sıra burada elle kurulur.
        let saat = try XCTUnwrap(gtk_widget_get_frame_clock(editor.metinGorunumu))
        var deger = GValue()
        g_value_init(&deger, gdk_frame_clock_get_type())
        g_value_set_object(&deger, UnsafeMutableRawPointer(saat))
        g_signal_emitv(&deger, g_signal_lookup("update", gdk_frame_clock_get_type()), 0, nil)
        g_value_unset(&deger)
        XCTAssertLessThan(okSayisi(editor.metinGorunumu), 150)
        kareleriBekle()
        let sayi = okSayisi(editor.metinGorunumu)
        XCTAssertGreaterThan(sayi, 3)
        XCTAssertLessThan(sayi, 150)
    }
}
