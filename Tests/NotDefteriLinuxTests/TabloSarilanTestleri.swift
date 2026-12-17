import XCTest
import CGtk
import Foundation
import NotDefteriCekirdek
@testable import NotDefteriLinux

final class TabloSarilanTestleri: XCTestCase {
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

    private func girisBul(_ widget: UnsafeMutablePointer<GtkWidget>) -> UnsafeMutablePointer<GtkWidget>? {
        if g_type_check_instance_is_a(UnsafeMutableRawPointer(widget).assumingMemoryBound(to: GTypeInstance.self), gtk_entry_get_type()) != 0 { return widget }
        var cocuk = gtk_widget_get_first_child(widget)
        while let mevcut = cocuk {
            if let giris = girisBul(mevcut) { return giris }
            cocuk = gtk_widget_get_next_sibling(mevcut)
        }
        return nil
    }

    private func tusGonder(_ widget: UnsafeMutablePointer<GtkWidget>, tus: UInt32, durum: UInt32) -> Bool {
        let denetleyiciler = gtk_widget_observe_controllers(widget)!
        defer { g_object_unref(UnsafeMutableRawPointer(denetleyiciler)) }
        for i in 0..<g_list_model_get_n_items(denetleyiciler) {
            guard let denetleyici = g_list_model_get_item(denetleyiciler, i) else { continue }
            defer { g_object_unref(denetleyici) }
            guard g_type_check_instance_is_a(denetleyici.assumingMemoryBound(to: GTypeInstance.self), gtk_event_controller_key_get_type()) != 0 else { continue }
            var parametreler = [GValue](repeating: GValue(), count: 4)
            g_value_init(&parametreler[0], gtk_event_controller_key_get_type())
            g_value_set_object(&parametreler[0], denetleyici)
            for j in [1, 2] { g_value_init(&parametreler[j], g_type_from_name("guint")) }
            g_value_set_uint(&parametreler[1], tus)
            g_value_set_uint(&parametreler[2], 0)
            g_value_init(&parametreler[3], gdk_modifier_type_get_type())
            g_value_set_flags(&parametreler[3], durum)
            var sonuc = GValue()
            g_value_init(&sonuc, g_type_from_name("gboolean"))
            g_signal_emitv(&parametreler, g_signal_lookup("key-pressed", gtk_event_controller_key_get_type()), 0, &sonuc)
            let islendi = g_value_get_boolean(&sonuc) != 0
            g_value_unset(&sonuc)
            for j in parametreler.indices { g_value_unset(&parametreler[j]) }
            if islendi { return true }
        }
        return false
    }

    private func tabloBilgisi(_ belge: NSAttributedString) -> (aralik: NSRange, model: TabloModeli)? {
        var sonuc: (NSRange, TabloModeli)?
        belge.enumerateAttribute(kTabloGorselAnahtari, in: NSRange(location: 0, length: belge.length)) { _, alt, stop in
            guard let model = TabloModeli(oznitelik: belge.attribute(kTabloModeliAnahtari, at: alt.location, effectiveRange: nil)) else { return }
            sonuc = (alt, model)
            stop.pointee = true
        }
        return sonuc
    }

    func testDarPenceredeSarilirSessizdirVeHucreDuzenlemeCalisir() throws {
        try XCTSkipUnless(Self.gtkHazir, "GTK grafik ekranı yok.")
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NOTDEFTERI_KOK"]?.hasPrefix("/tmp/") == true,
                          "Bütünleşme testi sentetik NOTDEFTERI_KOK gerektirir.")
        let uygulama = try XCTUnwrap(gtk_application_new("org.notdefteri.WrappedTable-" + UUID().uuidString, GApplicationFlags(rawValue: 1 << 5)))
        defer { g_object_unref(UnsafeMutableRawPointer(uygulama)) }
        XCTAssertNotEqual(g_application_register(UnsafeMutableRawPointer(uygulama).assumingMemoryBound(to: GApplication.self), nil, nil), 0)
        let pencere = LinuxPencere(uygulama: uygulama)
        defer { gtk_window_destroy(nd_window(pencere.pencere)) }
        let editor = LinuxEditor(pencere: pencere)
        pencere.editor = editor
        LinuxGorseller.kur(pencere: pencere, editor: editor)
        LinuxTablolar.kur(editor: editor)
        let klasor = notlarKlasoru().appendingPathComponent("WrappedTable-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: klasor, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: klasor) }
        let url = klasor.appendingPathComponent("index.md")
        let icerik = "Önce\n\n" +
            "| Özellik | Linux GTK4 Durumu ve Detaylı Açıklama | Beklenen Görünüm |\n" +
            "| --- | --- | --- |\n" +
            "| Tablo Hücre Düzenleme | Pencere daraldığında uzun metinli sütunların sarılması veya taşması | Yatayda pencereye sığar |\n" +
            "| Punto | 24pt ve 28pt metinlerde satır yüksekliği ve kırpılma | Harflerin altı kesilmez |\n" +
            "\nSonra\n"
        try icerik.write(to: url, atomically: true, encoding: .utf8)
        // Dar pencereyle aç: tablo açılışta da görünür genişliğe sarılmalı.
        gtk_window_set_default_size(nd_window(pencere.pencere), 640, 900)
        var acildi = false
        editor.notuAc(url) { acildi = $0 }
        guard bekle({ acildi }) else { XCTFail("Sentetik not açılamadı"); return }
        gtk_window_present(nd_window(pencere.pencere))
        XCTAssertTrue(bekle { gtk_widget_get_mapped(editor.metinGorunumu) != 0 })
        guard bekle({
            guard let bilgi = self.tabloBilgisi(editor.belge), let sinir = bilgi.model.enCokKarakterSutunu else { return false }
            return bilgi.model.gorsel().metin == (editor.belge.string as NSString).substring(with: bilgi.aralik)
                && (editor.belge.string as NSString).substring(with: bilgi.aralik).split(separator: "\n").count > 6
                && sinir > 0
        }) else { XCTFail("Tablo dar pencerede sarılmadı: \(editor.belge.string)"); return }
        let ilkBilgi = try XCTUnwrap(tabloBilgisi(editor.belge))
        // Sessiz: not düzenlendi sayılmaz, dosya değişmez, kayıt kaynak Markdown'ı verir.
        XCTAssertFalse(editor.kaydedilmemisDegisiklikVar, "yeniden sarma notu kirletmemeli")
        XCTAssertEqual(markdownMetniUret(editor.belge), icerik)
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), icerik)
        // Geri alınacak adım eklenmedi: Ctrl+Z belgeyi değiştirmemeli.
        gtk_widget_grab_focus(editor.metinGorunumu)
        let oncekiBelge = editor.belge.string
        XCTAssertTrue(tusGonder(editor.metinGorunumu, tus: 0x7a, durum: GDK_CONTROL_MASK.rawValue))
        RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        while g_main_context_iteration(nil, 0) != 0 {}
        XCTAssertEqual(editor.belge.string, oncekiBelge, "sarma geri alma adımı eklememeli")

        // Sarılmış hücrenin ikinci görsel satırına tıklama doğru hücreyi açar.
        let model1 = try XCTUnwrap(tabloBilgisi(editor.belge)?.model)
        let parcalar10 = try XCTUnwrap(model1.hucreParcalari(satir: 1, sutun: 0))
        XCTAssertGreaterThan(parcalar10.count, 1)
        let ikinciParca = parcalar10[1]
        let konum = (editor.belge.string as NSString).range(of: "┌").location + ikinciParca.gorselAralik.location + 1
        let gorunum: UnsafeMutablePointer<GtkTextView> = GtkKoprusu.gtkIsaretci(UnsafeMutableRawPointer(editor.metinGorunumu))
        var iter = LinuxMetinDonusumu.iter(editor.tampon, konum)
        var kare = GdkRectangle()
        gtk_text_view_get_iter_location(gorunum, &iter, &kare)
        var x: Int32 = 0, y: Int32 = 0
        gtk_text_view_buffer_to_window_coords(gorunum, GTK_TEXT_WINDOW_WIDGET, kare.x + 2, kare.y + max(1, kare.height / 2), &x, &y)
        XCTAssertTrue(editor.tiklamaOncesi.contains { $0(Double(x), Double(y)) }, "ikinci görsel satır tıklaması hücreyi açmalı")
        XCTAssertTrue(bekle { self.girisBul(editor.metinGorunumu) != nil })
        let giris = try XCTUnwrap(girisBul(editor.metinGorunumu))
        g_object_ref(UnsafeMutableRawPointer(giris))
        defer { g_object_unref(UnsafeMutableRawPointer(giris)) }
        XCTAssertEqual(String(cString: gtk_editable_get_text(OpaquePointer(giris))),
                       try XCTUnwrap(model1.hucre(satir: 1, sutun: 0)))
        // Hücreyi düzenle; geri al ve yinele sarılmış görselde de çalışmalı.
        let duzenli = "Düzenleme uzun bir hücre değeri oldu ve sarılmalı"
        gtk_editable_set_text(OpaquePointer(giris), duzenli)
        XCTAssertTrue(bekle { markdownMetniUret(editor.belge).contains(duzenli) })
        XCTAssertTrue(tusGonder(giris, tus: 0x7a, durum: GDK_CONTROL_MASK.rawValue))
        XCTAssertTrue(bekle { markdownMetniUret(editor.belge) == icerik }, "tek geri alma düzenlemeyi geri almalı")
        XCTAssertTrue(tusGonder(giris, tus: 0x79, durum: GDK_CONTROL_MASK.rawValue))
        XCTAssertTrue(bekle { markdownMetniUret(editor.belge).contains(duzenli) }, "yineleme düzenlemeyi geri getirmeli")
        // Girişi kapat; giriş kapalıyken tampon üzerinden sarılmış parçayı silip yaz.
        XCTAssertTrue(tusGonder(giris, tus: 0xff1b, durum: 0))
        RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        while g_main_context_iteration(nil, 0) != 0 {}
        let bilgi2 = try XCTUnwrap(tabloBilgisi(editor.belge))
        let model2 = bilgi2.model
        let hucre11 = try XCTUnwrap(model2.hucre(satir: 1, sutun: 1))
        let parca11 = try XCTUnwrap(model2.hucreParcalari(satir: 1, sutun: 1))
        XCTAssertGreaterThan(parca11.count, 2)
        let silinecek = parca11[2]
        let dilim = (hucre11 as NSString).substring(with: silinecek.kaynakAralik)
        XCTAssertFalse(dilim.isEmpty)
        let secimAralik = NSRange(location: bilgi2.aralik.location + silinecek.gorselAralik.location,
                                  length: silinecek.gorselAralik.length)
        LinuxMetinDonusumu.secimiAyarla(editor.tampon, secimAralik)
        gtk_text_buffer_delete_selection(editor.tampon, 1, 1)
        gtk_text_buffer_insert_interactive_at_cursor(editor.tampon, "ZZ", -1, 1)
        // Silme çizilen parçayı kaldırır; kesim boşluğu kaynakta kalır (çizilen uzunluk silinir).
        let beklenenHucre = (hucre11 as NSString).replacingCharacters(
            in: NSRange(location: silinecek.kaynakAralik.location, length: silinecek.gorselAralik.length), with: "ZZ")
        XCTAssertTrue(bekle {
            guard let model = self.tabloBilgisi(editor.belge)?.model else { return false }
            return model.hucre(satir: 1, sutun: 1) == beklenenHucre
        }, "sarma parçasında sil/ekle doğru hücre konumuna yazmalı; belge: \(editor.belge.string)")

        // Pencere genişleyince seçim aynı mantıksal konumda kalmalı, kayıt metni değişmemeli.
        let secimOnce = LinuxMetinDonusumu.secim(editor.tampon)
        let oncekiModel = try XCTUnwrap(tabloBilgisi(editor.belge)?.model)
        let oncekiAralik = try XCTUnwrap(tabloBilgisi(editor.belge)?.aralik)
        let gorunenOnce = try XCTUnwrap(oncekiModel.hucreKonumu(gorselKonumu: secimOnce.location - oncekiAralik.location))
        let markdownOnce = markdownMetniUret(editor.belge)
        let sinirOnce = try XCTUnwrap(oncekiModel.enCokKarakterSutunu)
        gtk_window_set_default_size(nd_window(pencere.pencere), 1200, 900)
        gtk_widget_set_size_request(pencere.pencere, 1200, 900)
        gtk_widget_queue_resize(pencere.pencere)
        XCTAssertTrue(bekle {
            guard let sinir = self.tabloBilgisi(editor.belge)?.model.enCokKarakterSutunu else { return false }
            return sinir > sinirOnce
        }, "geniş pencerede sınır büyümeli")
        let bilgi3 = try XCTUnwrap(tabloBilgisi(editor.belge))
        let secimSonra = LinuxMetinDonusumu.secim(editor.tampon)
        let gorunenSonra = try XCTUnwrap(bilgi3.model.hucreKonumu(gorselKonumu: secimSonra.location - bilgi3.aralik.location))
        XCTAssertEqual(gorunenSonra.satir, gorunenOnce.satir)
        XCTAssertEqual(gorunenSonra.sutun, gorunenOnce.sutun)
        XCTAssertEqual(gorunenSonra.gorunenKonumu, gorunenOnce.gorunenKonumu, "seçim mantıksal konumu korunmalı")
        XCTAssertEqual(markdownMetniUret(editor.belge), markdownOnce, "yeniden sarma kayıt metnini değiştirmemeli")
        // Kirli bayrağı burada sınanmaz: otomatik kayıt zamanlayıcısı arada çalışmış olabilir.
        XCTAssertTrue(editor.simdiKaydet())
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), markdownOnce)
    }

    // MARK: - Genişlik değişiminde geçmiş (issue #25 düzeltmeleri)

    private func ac(_ icerik: String, _ en: Int32) throws -> (pencere: LinuxPencere, editor: LinuxEditor, url: URL) {
        let uygulama = try XCTUnwrap(gtk_application_new("org.notdefteri.WrappedHistory-" + UUID().uuidString, GApplicationFlags(rawValue: 1 << 5)))
        let pencere = LinuxPencere(uygulama: uygulama)
        let editor = LinuxEditor(pencere: pencere)
        pencere.editor = editor
        LinuxGorseller.kur(pencere: pencere, editor: editor)
        LinuxTablolar.kur(editor: editor)
        let klasor = notlarKlasoru().appendingPathComponent("WrappedHistory-" + UUID().uuidString)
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
            guard let sinir = self.tabloBilgisi(editor.belge)?.model.enCokKarakterSutunu,
                  let guncel = LinuxTablolar.enCokKarakterSutunu(editor: editor) else { return false }
            return sinir == guncel
        }, "açılışta tablo güncel sınıra sarılmalı")
        return (pencere, editor, url)
    }

    private func pompala(_ sure: Double = 0.03) {
        let son = Date().addingTimeInterval(sure)
        repeat {
            while g_main_context_iteration(nil, 0) != 0 {}
            RunLoop.current.run(until: Date().addingTimeInterval(0.002))
        } while Date() < son
    }

    private func boyutuDegistir(_ pencere: LinuxPencere, _ editor: LinuxEditor, _ en: Int32) {
        gtk_window_set_default_size(nd_window(pencere.pencere), en, 900)
        gtk_widget_set_size_request(pencere.pencere, en, 900)
        gtk_widget_queue_resize(pencere.pencere)
        XCTAssertTrue(bekle {
            guard let sinir = self.tabloBilgisi(editor.belge)?.model.enCokKarakterSutunu,
                  let guncel = LinuxTablolar.enCokKarakterSutunu(editor: editor) else { return false }
            return sinir == guncel
        }, "\(en) px genişlikte tablo güncel sınıra sarılmalı")
    }

    private func yaz(_ editor: LinuxEditor, _ konum: Int, _ metin: String) {
        LinuxMetinDonusumu.secimiAyarla(editor.tampon, NSRange(location: konum, length: 0))
        gtk_text_buffer_insert_interactive_at_cursor(editor.tampon, metin, -1, 1)
        pompala(0.05)
    }

    /// Hücre girişini tıklamayla açar; giriş açık kalır, çağıran kapatır.
    private func hucreGirisiAc(_ editor: LinuxEditor, tabloIndeksi: Int, satir: Int, sutun: Int) -> UnsafeMutablePointer<GtkWidget>? {
        let kayitlar = LinuxTablolar.kayitlar(editor: editor)
        guard kayitlar.indices.contains(tabloIndeksi),
              let parca = kayitlar[tabloIndeksi].model.hucreParcalari(satir: satir, sutun: sutun)?.first else { return nil }
        let konum = kayitlar[tabloIndeksi].aralik.location + parca.gorselAralik.location
            + (parca.gorselAralik.length > 0 ? 1 : 0)
        let gorunum: UnsafeMutablePointer<GtkTextView> = GtkKoprusu.gtkIsaretci(UnsafeMutableRawPointer(editor.metinGorunumu))
        var iter = LinuxMetinDonusumu.iter(editor.tampon, konum)
        var kare = GdkRectangle()
        gtk_text_view_get_iter_location(gorunum, &iter, &kare)
        var x: Int32 = 0, y: Int32 = 0
        gtk_text_view_buffer_to_window_coords(gorunum, GTK_TEXT_WINDOW_WIDGET, kare.x + 2,
                                              kare.y + max(1, kare.height / 2), &x, &y)
        guard editor.tiklamaOncesi.contains(where: { $0(Double(x), Double(y)) }) else { return nil }
        guard bekle({ self.girisBul(editor.metinGorunumu) != nil }) else { return nil }
        return girisBul(editor.metinGorunumu)
    }

    /// Hücreyi giriş üzerinden düzenler; başarıda girişi kapatır.
    private func hucreyiDuzenle(_ editor: LinuxEditor, tabloIndeksi: Int, satir: Int, sutun: Int, yeni: String) -> Bool {
        let kayitlar = LinuxTablolar.kayitlar(editor: editor)
        guard kayitlar.indices.contains(tabloIndeksi),
              let parca = kayitlar[tabloIndeksi].model.hucreParcalari(satir: satir, sutun: sutun)?.first else { return false }
        let konum = kayitlar[tabloIndeksi].aralik.location + parca.gorselAralik.location
            + (parca.gorselAralik.length > 0 ? 1 : 0)
        let gorunum: UnsafeMutablePointer<GtkTextView> = GtkKoprusu.gtkIsaretci(UnsafeMutableRawPointer(editor.metinGorunumu))
        var iter = LinuxMetinDonusumu.iter(editor.tampon, konum)
        var kare = GdkRectangle()
        gtk_text_view_get_iter_location(gorunum, &iter, &kare)
        var x: Int32 = 0, y: Int32 = 0
        gtk_text_view_buffer_to_window_coords(gorunum, GTK_TEXT_WINDOW_WIDGET, kare.x + 2,
                                              kare.y + max(1, kare.height / 2), &x, &y)
        guard editor.tiklamaOncesi.contains(where: { $0(Double(x), Double(y)) }) else { return false }
        guard bekle({ self.girisBul(editor.metinGorunumu) != nil }) else { return false }
        let giris = girisBul(editor.metinGorunumu)!
        g_object_ref(UnsafeMutableRawPointer(giris))
        gtk_editable_set_text(OpaquePointer(giris), yeni)
        let tam = bekle { markdownMetniUret(editor.belge).contains(yeni) }
        _ = tusGonder(giris, tus: 0xff1b, durum: 0)
        g_object_unref(UnsafeMutableRawPointer(giris))
        pompala(0.05)
        return tam
    }

    /// Geri alma/yineleme ile hedef Markdown'a varılana dek sürer; adım kalmazsa da durur.
    private func hedefeKadar(_ editor: LinuxEditor, _ hedef: String, ileri: Bool) -> Bool {
        for _ in 0..<300 {
            if markdownMetniUret(editor.belge) == hedef { return true }
            let once = markdownMetniUret(editor.belge)
            editor.geriAlIstendi(ileri: ileri)
            pompala(0.02)
            if markdownMetniUret(editor.belge) == once, markdownMetniUret(editor.belge) != hedef { return false }
        }
        return markdownMetniUret(editor.belge) == hedef
    }

    private var ornekIcerik: String {
        "Önce\n\n" +
        "| Özellik Adı | Linux GTK4 Durumu ve Detaylı Açıklama | Beklenen Görsel Davranış | Öncelik |\n" +
        "| --- | --- | --- | --- |\n" +
        "| Tablo Hücre Düzenleme | Pencere daraldığında uzun metinli sütunların sarılması veya taşması | Yatayda pencereyi kilitlememeli ve okunabilir kalmalı | Yüksek |\n" +
        "| Punto Ölçekleme | 24pt ve 28pt metinlerde satır yüksekliği ve kırpılma | Harflerin alt ve üst uzantıları kesilmemeli | Yüksek |\n" +
        "\nAra metin burada.\n\n" +
        "| Birinci | İkinci Uzun Sütun Başlığı | Üçüncü |\n" +
        "| --- | --- | --- |\n" +
        "| kısa | pencere boyutu değişince konumlar kaymamalı kesinlikle | orta değer | \n" +
        "\nSonra\n"
    }

    func testGenislikDegisimindeYazmaVeHucreDuzenlemeGeriAlYinele() throws {
        try XCTSkipUnless(Self.gtkHazir, "GTK grafik ekranı yok.")
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NOTDEFTERI_KOK"]?.hasPrefix("/tmp/") == true,
                          "Bütünleşme testi sentetik NOTDEFTERI_KOK gerektirir.")
        let (pencere, editor, url) = try ac(ornekIcerik, 1150)
        defer {
            gtk_window_destroy(nd_window(pencere.pencere))
            try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
        }
        XCTAssertEqual(markdownMetniUret(editor.belge), ornekIcerik)
        // s27 adımları: belge sonuna yaz, ara metne yaz, hücre düzenle.
        yaz(editor, (editor.belge.string as NSString).length, "SONDAKIYAZI")
        let ara = (editor.belge.string as NSString).range(of: "Ara metin burada.").location
        XCTAssertNotEqual(ara, NSNotFound)
        yaz(editor, ara + ("Ara metin burada." as NSString).length, " ARALIKLI")
        XCTAssertTrue(hucreyiDuzenle(editor, tabloIndeksi: 0, satir: 1, sutun: 1,
                                     yeni: "Düzenlenmiş hücre değeri burada uzundur"))
        let sonHal = markdownMetniUret(editor.belge)
        XCTAssertNotEqual(sonHal, ornekIcerik)
        // Daralt: sessiz sarma adım konumlarını kaydırmamalı, geri alma doğru yeri bulmalı.
        boyutuDegistir(pencere, editor, 640)
        XCTAssertEqual(markdownMetniUret(editor.belge), sonHal, "yeniden sarma Markdown'ı değiştirmemeli")
        XCTAssertTrue(hedefeKadar(editor, ornekIcerik, ileri: false), "dar genişlikte hepsi geri alınmalı")
        XCTAssertTrue(hedefeKadar(editor, sonHal, ileri: true), "dar genişlikte hepsi yinelenmeli")
        // Ortaya al (dar→geniş→dar döngüsünün öbür yönü) ve yeniden dene.
        boyutuDegistir(pencere, editor, 800)
        XCTAssertTrue(hedefeKadar(editor, ornekIcerik, ileri: false), "orta genişlikte hepsi geri alınmalı")
        XCTAssertTrue(hedefeKadar(editor, sonHal, ileri: true), "orta genişlikte hepsi yinelenmeli")
        XCTAssertTrue(editor.simdiKaydet())
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), sonHal)
    }

    func testTabloyuKapsayanSecimSilmeGenislikDegisimindeGeriAlinir() throws {
        try XCTSkipUnless(Self.gtkHazir, "GTK grafik ekranı yok.")
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NOTDEFTERI_KOK"]?.hasPrefix("/tmp/") == true,
                          "Bütünleşme testi sentetik NOTDEFTERI_KOK gerektirir.")
        let (pencere, editor, url) = try ac(ornekIcerik, 1150)
        defer {
            gtk_window_destroy(nd_window(pencere.pencere))
            try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
        }
        let kayitlar = LinuxTablolar.kayitlar(editor: editor)
        XCTAssertEqual(kayitlar.count, 2)
        // Tabloyu tam kapsayan seçim (önünde/solunda komşu karakterlerle) silinir.
        let secim = NSRange(location: kayitlar[0].aralik.location - 2, length: kayitlar[0].aralik.length + 4)
        LinuxMetinDonusumu.secimiAyarla(editor.tampon, secim)
        gtk_text_buffer_delete_selection(editor.tampon, 1, 1)
        pompala(0.1)
        let silinmisHal = markdownMetniUret(editor.belge)
        XCTAssertFalse(silinmisHal.contains("Özellik Adı"), "tablo silinmeli")
        boyutuDegistir(pencere, editor, 640)
        XCTAssertTrue(hedefeKadar(editor, ornekIcerik, ileri: false), "silme dar genişlikte geri alınmalı")
        XCTAssertTrue(hedefeKadar(editor, silinmisHal, ileri: true), "silme dar genişlikte yinelenmeli")
        boyutuDegistir(pencere, editor, 1150)
        XCTAssertTrue(hedefeKadar(editor, ornekIcerik, ileri: false), "silme geniş genişlikte geri alınmalı")
        XCTAssertTrue(hedefeKadar(editor, silinmisHal, ileri: true), "silme geniş genişlikte yinelenmeli")
    }

    func testRastgeleIslemlerGeriAlYineleIleBirebir() throws {
        try XCTSkipUnless(Self.gtkHazir, "GTK grafik ekranı yok.")
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NOTDEFTERI_KOK"]?.hasPrefix("/tmp/") == true,
                          "Bütünleşme testi sentetik NOTDEFTERI_KOK gerektirir.")
        let (pencere, editor, url) = try ac(ornekIcerik, 1150)
        defer {
            gtk_window_destroy(nd_window(pencere.pencere))
            try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
        }
        XCTAssertEqual(markdownMetniUret(editor.belge), ornekIcerik)
        // Sabit tohumlu rasgele sürücü: yaz / işaret sonuna yaz / hücre düzenle /
        // genişlik değiştir / sil / tablo sil; her adımda belgeden yeniden konum alınır.
        var tohum: UInt64 = 0x5EED_2025
        func rasgele() -> UInt64 {
            tohum = tohum &* 6364136223846793005 &+ 1442695040888963407
            return tohum >> 33
        }
        let kelimeler = ["alfa ", "beta ", "gama ", "uçan ", "x1 "]
        let genislikler: [Int32] = [480, 640, 800, 1150]
        var simdikiEn: Int32 = 1150
        for _ in 0..<30 {
            let secim = Int(rasgele() % 7)
            let belge = editor.belge.string as NSString
            switch secim {
            case 0:
                yaz(editor, belge.length, kelimeler[Int(rasgele() % UInt64(kelimeler.count))])
            case 1:
                let araAralik = belge.range(of: "Ara metin burada.")
                if araAralik.location != NSNotFound {
                    yaz(editor, NSMaxRange(araAralik), kelimeler[Int(rasgele() % UInt64(kelimeler.count))])
                }
            case 2:
                let onceAralik = belge.range(of: "Önce")
                if onceAralik.location != NSNotFound {
                    yaz(editor, NSMaxRange(onceAralik), kelimeler[Int(rasgele() % UInt64(kelimeler.count))])
                }
            case 3:
                let kayitlar = LinuxTablolar.kayitlar(editor: editor)
                if !kayitlar.isEmpty {
                    let t = Int(rasgele() % UInt64(kayitlar.count))
                    let model = kayitlar[t].model
                    _ = hucreyiDuzenle(editor, tabloIndeksi: t,
                                       satir: Int(rasgele() % UInt64(max(1, model.satirSayisi))),
                                       sutun: Int(rasgele() % UInt64(max(1, model.sutunSayisi))),
                                       yeni: "Rasgele \(rasgele() % 1000) uzun hücre değeri metni burada")
                }
            case 4:
                var yeniEn = genislikler[Int(rasgele() % 4)]
                if yeniEn == simdikiEn { yeniEn = genislikler[(genislikler.firstIndex(of: yeniEn)! + 1) % 4] }
                simdikiEn = yeniEn
                gtk_window_set_default_size(nd_window(pencere.pencere), yeniEn, 900)
                gtk_widget_set_size_request(pencere.pencere, yeniEn, 900)
                gtk_widget_queue_resize(pencere.pencere)
                _ = bekle {
                    guard let sinir = self.tabloBilgisi(editor.belge)?.model.enCokKarakterSutunu,
                          let guncel = LinuxTablolar.enCokKarakterSutunu(editor: editor) else { return false }
                    return sinir == guncel
                }
                pompala(0.05)
            case 5:
                // Belge sonundaki düz metinden bir parça sil (tabloya dokunuyorsa vazgeç).
                let kayitlar = LinuxTablolar.kayitlar(editor: editor)
                let aralik = NSRange(location: max(0, belge.length - 6), length: min(6, belge.length))
                if aralik.length > 0, !kayitlar.contains(where: { NSIntersectionRange($0.aralik, aralik).length > 0 }) {
                    LinuxMetinDonusumu.secimiAyarla(editor.tampon, aralik)
                    gtk_text_buffer_delete_selection(editor.tampon, 1, 1)
                    pompala(0.05)
                }
            default:
                let kayitlar = LinuxTablolar.kayitlar(editor: editor)
                if !kayitlar.isEmpty {
                    let kayit = kayitlar[Int(rasgele() % UInt64(kayitlar.count))]
                    LinuxMetinDonusumu.secimiAyarla(editor.tampon, kayit.aralik)
                    gtk_text_buffer_delete_selection(editor.tampon, 1, 1)
                    pompala(0.05)
                }
            }
            pompala(0.02)
        }
        // Üste yinele (rastgele geri almalar varsa), son hal o; sonra hepsini geri al ve yinele.
        for _ in 0..<400 {
            let once = markdownMetniUret(editor.belge)
            editor.geriAlIstendi(ileri: true)
            pompala(0.02)
            if markdownMetniUret(editor.belge) == once { break }
        }
        let sonHal = markdownMetniUret(editor.belge)
        XCTAssertTrue(hedefeKadar(editor, ornekIcerik, ileri: false),
                      "hepsi geri alınca Markdown başlangıçla aynı olmalı; son hal:\n\(markdownMetniUret(editor.belge))")
        XCTAssertTrue(hedefeKadar(editor, sonHal, ileri: true),
                      "hepsi yinelenince Markdown son halle birebir aynı olmalı")
    }

    func testTabloDaraltildigindaKullanilabilirAlaninCogunuKaplarVeTasmaz() throws {
        try XCTSkipUnless(Self.gtkHazir, "GTK grafik ekranı yok.")
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NOTDEFTERI_KOK"]?.hasPrefix("/tmp/") == true,
                          "Bütünleşme testi sentetik NOTDEFTERI_KOK gerektirir.")
        let (pencere, editor, _) = try ac(ornekIcerik, 1150)
        defer { gtk_window_destroy(nd_window(pencere.pencere)) }
        let gorunum: UnsafeMutablePointer<GtkTextView> = GtkKoprusu.gtkIsaretci(UnsafeMutableRawPointer(editor.metinGorunumu))
        for en in [1150, 800, 640] as [Int32] {
            if en != 1150 { boyutuDegistir(pencere, editor, en) }
            let kayitlar = LinuxTablolar.kayitlar(editor: editor)
            let kayit = try XCTUnwrap(kayitlar.first)
            let karakter = try XCTUnwrap(LinuxTablolar.karakterGenisligi(editor: editor))
            XCTAssertGreaterThan(karakter, 0)
            let sinir = try XCTUnwrap(kayit.model.enCokKarakterSutunu)
            let yatay = gtk_scrollable_get_hadjustment(OpaquePointer(editor.metinGorunumu))!
            let kullanilabilir = gtk_adjustment_get_page_size(yatay)
                - Double(gtk_text_view_get_left_margin(gorunum))
                - Double(gtk_text_view_get_right_margin(gorunum)) - 14
            XCTAssertGreaterThan(kullanilabilir, 0)
            // Ölçülen karakter genişliğiyle sınır, kullanılabilir alanı aşmamalı.
            XCTAssertLessThanOrEqual(Double(sinir) * karakter, kullanilabilir + karakter, "\(en) px: sınır taşıyor")
            // Daraltma gerekiyorsa (doğal genişlik sığmıyorsa) tablo alanın en az %90'ını kaplar.
            let dogal = kayit.model.sinirlayarak(nil).gorsel()
            let dogalKarakter = (dogal.metin.components(separatedBy: "\n").first ?? "").count
            if Double(dogalKarakter) * karakter > kullanilabilir {
                // Gerçek çizim genişliği: ilk çerçeve satırının piksel genişliği.
                let ns = editor.belge.string as NSString
                let satirAraligi = ns.lineRange(for: NSRange(location: kayit.aralik.location, length: 0))
                var bas = LinuxMetinDonusumu.iter(editor.tampon, kayit.aralik.location)
                var son = LinuxMetinDonusumu.iter(editor.tampon, NSMaxRange(satirAraligi) - 1)
                var a = GdkRectangle(), b = GdkRectangle()
                gtk_text_view_get_iter_location(gorunum, &bas, &a)
                gtk_text_view_get_iter_location(gorunum, &son, &b)
                let cizilen = Double(b.x - a.x)
                XCTAssertLessThanOrEqual(cizilen, kullanilabilir + 2, "\(en) px: çizim taşıyor")
                XCTAssertGreaterThanOrEqual(cizilen / kullanilabilir, 0.90,
                                            "\(en) px: tablo kullanılabilir alanın %90'ından azını kullanıyor (\(cizilen)/\(kullanilabilir))")
            }
        }
    }

    func testKodRenkleriAcilisVeYenidenSarmaSonrasiKorunur() throws {
        try XCTSkipUnless(Self.gtkHazir, "GTK grafik ekranı yok.")
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NOTDEFTERI_KOK"]?.hasPrefix("/tmp/") == true,
                          "Bütünleşme testi sentetik NOTDEFTERI_KOK gerektirir.")
        let uygulama = try XCTUnwrap(gtk_application_new("org.notdefteri.WrappedCodeColors-" + UUID().uuidString, GApplicationFlags(rawValue: 1 << 5)))
        defer { g_object_unref(UnsafeMutableRawPointer(uygulama)) }
        let pencere = LinuxPencere(uygulama: uygulama)
        defer { gtk_window_destroy(nd_window(pencere.pencere)) }
        let editor = LinuxEditor(pencere: pencere)
        pencere.editor = editor
        LinuxGorseller.kur(pencere: pencere, editor: editor)
        LinuxTablolar.kur(editor: editor)
        LinuxKodVeUyari.kur(pencere: pencere, editor: editor)
        var sessizBildirimSayisi = 0
        editor.degisiklikSonrasi.append { sessizBildirimSayisi += 1 }
        let klasor = notlarKlasoru().appendingPathComponent("WrappedCodeColors-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: klasor, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: klasor) }
        let url = klasor.appendingPathComponent("index.md")
        let icerik = ornekIcerik + "\n```swift\nfunc testFonksiyonu(deger: Int) -> String {\n    return \"Büyük değer\"\n}\n```\n"
        try icerik.write(to: url, atomically: true, encoding: .utf8)
        gtk_window_set_default_size(nd_window(pencere.pencere), 640, 900)
        var acildi = false
        editor.notuAc(url) { acildi = $0 }
        guard bekle({ acildi }) else { XCTFail("Sentetik not açılamadı"); return }
        gtk_window_present(nd_window(pencere.pencere))
        XCTAssertTrue(bekle { gtk_widget_get_mapped(editor.metinGorunumu) != 0 })
        func renkliMi() -> Bool {
            let ns = editor.belge.string as NSString
            let konum = ns.range(of: "return \"Büyük").location
            guard konum != NSNotFound else { return false }
            var iter = GtkKoprusu.iter(editor.tampon, utf16: konum + 1)
            let liste = gtk_text_iter_get_tags(&iter)
            defer { g_slist_free(liste) }
            var oge = liste
            while let dugum = oge {
                let nesne = dugum.pointee.data!.assumingMemoryBound(to: GObject.self)
                var ad = GValue()
                g_value_init(&ad, g_type_from_name("gchararray"))
                g_object_get_property(nesne, "name", &ad)
                let bulundu = g_value_get_string(&ad).map { String(cString: $0).hasPrefix("kod-") } ?? false
                g_value_unset(&ad)
                if bulundu { return true }
                oge = dugum.pointee.next
            }
            return false
        }
        // Dar pencerede açılış: yeniden sarma renklendirmeyi iptal etmemeli, kayıt kirlenmemeli.
        XCTAssertTrue(bekle { self.tabloBilgisi(editor.belge)?.model.enCokKarakterSutunu != nil },
                      "açılışta sarma uygulanmalı")
        XCTAssertTrue(bekle(renkliMi), "kod renkleri açılış ve yeniden sarma sonrası korunmalı")
        XCTAssertFalse(editor.kaydedilmemisDegisiklikVar, "sessiz sarma notu kirletmemeli")
        let sayiOnce = sessizBildirimSayisi
        boyutuDegistir(pencere, editor, 1150)
        XCTAssertTrue(bekle(renkliMi), "genişlemede kod renkleri korunmalı")
        XCTAssertTrue(bekle { sessizBildirimSayisi > sayiOnce },
                      "sessiz sarma görünüm kancalarını çalıştırmalı (sayaç eşit: \(sessizBildirimSayisi))")
        XCTAssertFalse(editor.kaydedilmemisDegisiklikVar, "sessiz sarma notu kirletmemeli")
    }

    // MARK: - Satır ayracı yazımı

    func testHucreGirisineYazilanAyraclarDosyayaBrOlarakGider() throws {
        try XCTSkipUnless(Self.gtkHazir, "GTK grafik ekranı yok.")
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NOTDEFTERI_KOK"]?.hasPrefix("/tmp/") == true,
                          "Bütünleşme testi sentetik NOTDEFTERI_KOK gerektirir.")
        let ayraclar: [(ad: String, ham: String)] = [
            ("U+0085", "\u{0085}"), ("U+2028", "\u{2028}"), ("U+2029", "\u{2029}"),
        ]
        for (ad, ham) in ayraclar {
            let (pencere, editor, url) = try ac(ornekIcerik, 1150)
            let ayracli = "bir\(ham)iki"
            let giris = try XCTUnwrap(hucreGirisiAc(editor, tabloIndeksi: 0, satir: 1, sutun: 0))
            g_object_ref(UnsafeMutableRawPointer(giris))
            gtk_editable_set_text(OpaquePointer(giris), ayracli)
            XCTAssertTrue(bekle { markdownMetniUret(editor.belge).contains("bir<br>iki") },
                          "\(ad): giriş metni kayda `<br>` olarak gitmeli")
            gtk_editable_set_position(OpaquePointer(giris), -1)
            var yer = gtk_editable_get_position(OpaquePointer(giris))
            gtk_editable_insert_text(OpaquePointer(giris), "EKSTRA", -1, &yer)
            XCTAssertTrue(bekle { markdownMetniUret(editor.belge).contains("bir<br>ikiEKSTRA") },
                          "\(ad): ek metin de girişten kayda gitmeli")
            XCTAssertTrue(editor.simdiKaydet())
            let dosyaMetni = try String(contentsOf: url, encoding: .utf8)
            XCTAssertTrue(dosyaMetni.contains("bir<br>iki"), "\(ad): \(dosyaMetni)")
            XCTAssertTrue(dosyaMetni.contains("bir<br>ikiEKSTRA"), "\(ad): \(dosyaMetni)")
            _ = tusGonder(giris, tus: 0xff1b, durum: 0)
            g_object_unref(UnsafeMutableRawPointer(giris))
            pompala(0.05)
            gtk_window_destroy(nd_window(pencere.pencere))
            try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
        }
    }

    func testHucreIcineAralikDegistirIleYapistirilanAyracImleciBozmaz() throws {
        try XCTSkipUnless(Self.gtkHazir, "GTK grafik ekranı yok.")
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NOTDEFTERI_KOK"]?.hasPrefix("/tmp/") == true,
                          "Bütünleşme testi sentetik NOTDEFTERI_KOK gerektirir.")
        let ayraclar: [(ad: String, ham: String)] = [
            ("U+0085", "\u{0085}"), ("U+2028", "\u{2028}"), ("U+2029", "\u{2029}"),
        ]
        for (ad, ham) in ayraclar {
            let (pencere, editor, url) = try ac(ornekIcerik, 1150)
            let ayracli = "bir\(ham)iki"
            let kayitlar = LinuxTablolar.kayitlar(editor: editor)
            let tabloKaydi = try XCTUnwrap(kayitlar.first)
            let parca = try XCTUnwrap(tabloKaydi.model.hucreParcalari(satir: 1, sutun: 0)?.first)
            let konum = tabloKaydi.aralik.location + parca.gorselAralik.location
            LinuxMetinDonusumu.secimiAyarla(editor.tampon, NSRange(location: konum, length: 0))
            editor.aralikDegistir(NSRange(location: konum, length: 0),
                                  ile: NSAttributedString(string: ayracli))
            XCTAssertTrue(bekle { markdownMetniUret(editor.belge).contains("bir<br>iki") },
                          "\(ad): yapıştırılan metin kayda `<br>` olarak gitmeli; \(markdownMetniUret(editor.belge))")
            // İmleç yapıştırılan metnin hemen sonunda kalmalı; ZZ tampon üzerinden yazılır.
            gtk_text_buffer_insert_interactive_at_cursor(editor.tampon, "ZZ", -1, 1)
            pompala(0.05)
            XCTAssertTrue(bekle { markdownMetniUret(editor.belge).contains("bir<br>ikiZZ") },
                          "\(ad): ZZ yapıştırılan metnin hemen sonunda olmalı; \(markdownMetniUret(editor.belge))")
            XCTAssertTrue(editor.simdiKaydet())
            let dosyaMetni = try String(contentsOf: url, encoding: .utf8)
            XCTAssertTrue(dosyaMetni.contains("bir<br>ikiZZ"), "\(ad): \(dosyaMetni)")
            if let acikGiris = girisBul(editor.metinGorunumu) {
                _ = tusGonder(acikGiris, tus: 0xff1b, durum: 0)
                pompala(0.03)
            }
            gtk_window_destroy(nd_window(pencere.pencere))
            try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
        }
    }
}
