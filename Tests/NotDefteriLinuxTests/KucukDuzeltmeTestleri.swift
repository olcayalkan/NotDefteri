import XCTest
import CGtk
import Foundation
#if canImport(Glibc)
import Glibc
#else
import Darwin
#endif
import NotDefteriCekirdek
@testable import NotDefteriLinux

/// Küçük düzeltmeler: pano görseli konum/sürüm denetimi, dosya listesi sızıntısı ve
/// ikiTamsayiGir hata etiketi. Kurulum SecimKorumaTestleri ile aynıdır.
final class KucukDuzeltmeTestleri: XCTestCase {
    private func olaylariIsle() {
        for _ in 0..<3 {
            GrafikTestOrtami.glibDongusu()
            RunLoop.current.run(until: Date().addingTimeInterval(0.001))
        }
    }

    /// Pencere/editör kurulumu SecimKorumaTestleri ile aynı; içerik parametreyle verilir.
    private func kurulum(icerik: String) throws -> (pencere: LinuxPencere, editor: LinuxEditor, klasor: URL, temizle: () -> Void) {
        try XCTSkipUnless(GrafikTestOrtami.hazir, "GTK grafik ekranı yok.")
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NOTDEFTERI_KOK"]?.hasPrefix("/tmp/") == true,
                          "Bütünleşme testi sentetik NOTDEFTERI_KOK gerektirir.")
        let kimlik = "org.notdefteri.KucukDuzeltme.t" + UUID().uuidString.replacingOccurrences(of: "-", with: "")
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
        let klasor = notlarKlasoru().appendingPathComponent("KucukDuzeltme-" + UUID().uuidString)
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
        return (pencere, editor, klasor, temizle)
    }

    /// Yalnız GLib döngüsü: ertelenmiş `degisiklikSonrasi` bildirimi gelmeden pano okuması bitsin.
    private func glibIsle() {
        #if canImport(Darwin)
        GrafikTestOrtami.beklemeDongusu(0.01)
        #else
        for _ in 0..<200 {
            var calisti = false
            while g_main_context_iteration(nil, 0) != 0 { calisti = true }
            if !calisti { break }
            g_usleep(2_000)
        }
        #endif
    }

    /// Panoya küçük bir GdkTexture koyar; doku ve pixbuf çağıranda bırakılır.
    private func panoyaDokuKoy(_ editor: LinuxEditor) throws -> (OpaquePointer, OpaquePointer) {
        let pixbuf = try XCTUnwrap(gdk_pixbuf_new(GDK_COLORSPACE_RGB, 1, 8, 4, 4))
        gdk_pixbuf_fill(pixbuf, 0xff0000ff)
        let doku = try XCTUnwrap(gdk_texture_new_for_pixbuf(pixbuf))
        gdk_clipboard_set_texture(gtk_widget_get_clipboard(editor.metinGorunumu), doku)
        return (doku, pixbuf)
    }

    private func dokuyuBirak(_ doku: OpaquePointer, _ pixbuf: OpaquePointer) {
        g_object_unref(UnsafeMutableRawPointer(doku))
        g_object_unref(UnsafeMutableRawPointer(pixbuf))
    }

    private func yapistir(_ editor: LinuxEditor) {
        var deger = GValue()
        g_value_init(&deger, gtk_text_view_get_type())
        g_value_set_object(&deger, UnsafeMutableRawPointer(editor.metinGorunumu))
        g_signal_emitv(&deger, g_signal_lookup("paste-clipboard", gtk_text_view_get_type()), 0, nil)
        g_value_unset(&deger)
    }

    private func gorselDosyalari(_ sayfaKlasoru: URL) -> [String] {
        let klasor = sayfaKlasoru.appendingPathComponent(kGorsellerKlasorAdi)
        return (try? FileManager.default.contentsOfDirectory(atPath: klasor.path)) ?? []
    }

    func testPanoGorseliOkumaSirasindaSonSilinirseEklenmezVeCokmez() throws {
        let (_, editor, klasor, temizle) = try kurulum(icerik: "0123456789ABCDEFGHIJ")
        defer { temizle() }
        let (doku, pixbuf) = try panoyaDokuKoy(editor)
        defer { dokuyuBirak(doku, pixbuf) }
        XCTAssertEqual(editor.belge.string, "0123456789ABCDEFGHIJ")
        LinuxMetinDonusumu.secimiAyarla(editor.tampon, NSRange(location: 20, length: 0))
        yapistir(editor)
        // Okuma bitmeden notun sonunu sil; eski konum (20) yeni uzunluğun (15) dışında kalır.
        editor.aralikDegistir(NSRange(location: 15, length: 5), ile: NSAttributedString(string: ""))
        glibIsle()
        XCTAssertEqual(editor.belge.string, "0123456789ABCDE")
        XCTAssertFalse(editor.belge.string.contains("\u{FFFC}"))
        XCTAssertTrue(gorselDosyalari(klasor).isEmpty, "Görseller klasörüne dosya kopyalanmamalı: \(gorselDosyalari(klasor))")
    }

    func testPanoGorseliOkumaSirasindaBastanSilinirseEklenmez() throws {
        let (_, editor, klasor, temizle) = try kurulum(icerik: "0123456789ABCDEFGHIJ")
        defer { temizle() }
        let (doku, pixbuf) = try panoyaDokuKoy(editor)
        defer { dokuyuBirak(doku, pixbuf) }
        XCTAssertEqual(editor.belge.string, "0123456789ABCDEFGHIJ")
        LinuxMetinDonusumu.secimiAyarla(editor.tampon, NSRange(location: 10, length: 0))
        yapistir(editor)
        // Baştan silme: eski konum (10) sınır içinde kalır ama kaymıştır; görsel eklenmemeli.
        editor.aralikDegistir(NSRange(location: 0, length: 3), ile: NSAttributedString(string: ""))
        glibIsle()
        XCTAssertEqual(editor.belge.string, "3456789ABCDEFGHIJ")
        XCTAssertFalse(editor.belge.string.contains("\u{FFFC}"))
        XCTAssertTrue(gorselDosyalari(klasor).isEmpty, "Görseller klasörüne dosya kopyalanmamalı: \(gorselDosyalari(klasor))")
    }

    func testHarfSonrasiHemenYapistirilanGorselEklenir() throws {
        let (_, editor, klasor, temizle) = try kurulum(icerik: "Merhaba")
        defer { temizle() }
        let (doku, pixbuf) = try panoyaDokuKoy(editor)
        defer { dokuyuBirak(doku, pixbuf) }
        XCTAssertEqual(editor.belge.string, "Merhaba")
        LinuxMetinDonusumu.secimiAyarla(editor.tampon, NSRange(location: 7, length: 0))
        // Harfi yazıp döngüyü işletmeden hemen yapıştır.
        gtk_text_buffer_insert_interactive_at_cursor(editor.tampon, "!", -1, 1)
        yapistir(editor)
        // Ertelenmiş bildirim önce gelsin; pano okuması GLib döngüsünde ondan sonra bitecek.
        // (Test ortamında bildirim Dispatch ana kuyruğundadır, GLib okumasından ayrı işler.)
        for _ in 0..<3 { RunLoop.current.run(until: Date().addingTimeInterval(0.02)) }
        let son = Date().addingTimeInterval(3)
        while !editor.belge.string.contains("\u{FFFC}"), Date() < son { olaylariIsle() }
        XCTAssertEqual(editor.belge.string, "Merhaba!\n\u{FFFC}")
        XCTAssertEqual((editor.belge.string as NSString).range(of: "\u{FFFC}").location, 9)
        XCTAssertEqual(gorselDosyalari(klasor).count, 1, "Görsel Görseller klasörüne kopyalanmalı")
    }

    /// GdkFileList, GTK'da GFile düğümlü bir GSList'tir. `gdk_file_list_new_from_list` GTK 4.8
    /// istediği için (hedef 4.6) liste doğrudan verilir; kapatma düğümleri ve öğeleri bırakır.
    private func dosyaListesiKur(_ dosyalar: [OpaquePointer?]) throws -> (OpaquePointer, () -> Void) {
        var liste: UnsafeMutablePointer<GSList>?
        for dosya in dosyalar { liste = g_slist_append(liste, UnsafeMutableRawPointer(try XCTUnwrap(dosya))) }
        let bas = try XCTUnwrap(liste)
        return (OpaquePointer(bas), { g_slist_free_full(bas) { g_object_unref($0) } })
    }

    /// `mallinfo2().uordblks` değeri; bildirim kapalı olduğundan libc simgesi dlsym ile bulunur.
    /// `struct mallinfo2` dokuz `size_t` alanıdır; dönüşü gizli bellek üzerinden gelir,
    /// `uordblks` yedinci alan (56. bayt) olarak okunur.
    private func kullanilanBellek() -> Int {
        typealias Mallinfo2Fn = @convention(c) (UnsafeMutableRawPointer) -> UnsafeMutableRawPointer
        #if canImport(Glibc)
        let adres = Glibc.dlsym(nil, "mallinfo2")
        #else
        let adres = Darwin.dlsym(nil, "mallinfo2")
        #endif
        guard let adres else {
            XCTFail("mallinfo2 simgesi bulunamadı")
            return 0
        }
        let fn = unsafeBitCast(adres, to: Mallinfo2Fn.self)
        var ham = [UInt8](repeating: 0, count: 128)
        ham.withUnsafeMutableBytes { _ = fn($0.baseAddress!) }
        return ham.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: 56, as: Int.self) }
    }

    func testDosyaListesiURLleriSizintiYok() throws {
        #if !arch(x86_64)
        throw XCTSkip("mallinfo2 çağrı düzeni yalnız x86_64 için yazıldı.")
        #else
        try XCTSkipUnless(GrafikTestOrtami.hazir, "GTK grafik ekranı yok.")
        let yollar = (0..<100).map { "/tmp/nd-sizinti/\($0).png" }
        let (kutu, kapat) = try dosyaListesiKur(yollar.map { g_file_new_for_path($0) })
        defer { kapat() }
        let ilk = try LinuxGorseller.dosyaListesiURLleri(kutu)
        XCTAssertEqual(ilk.map { $0.path }, yollar)
        for _ in 0..<10 { _ = try LinuxGorseller.dosyaListesiURLleri(kutu) }
        let once = kullanilanBellek()
        for _ in 0..<3000 { _ = try LinuxGorseller.dosyaListesiURLleri(kutu) }
        let sonra = kullanilanBellek()
        XCTAssertLessThan(sonra, once + 1_000_000, "bellek farkı \(sonra) - \(once) küçük kalmalı")
        let ikinci = try LinuxGorseller.dosyaListesiURLleri(kutu)
        XCTAssertEqual(ikinci.map { $0.path }, yollar, "Öğeler hâlâ geçerli olmalı")
        #endif
    }

    func testDosyaListesiURLleriHataYolundaSizintiYok() throws {
        #if !arch(x86_64)
        throw XCTSkip("mallinfo2 çağrı düzeni yalnız x86_64 için yazıldı.")
        #else
        try XCTSkipUnless(GrafikTestOrtami.hazir, "GTK grafik ekranı yok.")
        let urller = (0..<100).map { "http://ornek.com/dosya\($0).png" }
        let (kutu, kapat) = try dosyaListesiKur(urller.map { g_file_new_for_uri($0) })
        defer { kapat() }
        XCTAssertThrowsError(try LinuxGorseller.dosyaListesiURLleri(kutu))
        let once = kullanilanBellek()
        for _ in 0..<3000 {
            XCTAssertThrowsError(try LinuxGorseller.dosyaListesiURLleri(kutu))
        }
        let sonra = kullanilanBellek()
        XCTAssertLessThan(sonra, once + 1_000_000, "bellek farkı \(sonra) - \(once) küçük kalmalı")
        XCTAssertThrowsError(try LinuxGorseller.dosyaListesiURLleri(kutu))
        #endif
    }

    private func turuMu(_ widget: UnsafeMutablePointer<GtkWidget>, _ tur: GType) -> Bool {
        g_type_check_instance_is_a(UnsafeMutableRawPointer(widget).assumingMemoryBound(to: GTypeInstance.self), tur) != 0
    }

    private func widgetleriTopla(_ kok: UnsafeMutablePointer<GtkWidget>, _ kosul: (UnsafeMutablePointer<GtkWidget>) -> Bool) -> [UnsafeMutablePointer<GtkWidget>] {
        var sonuc: [UnsafeMutablePointer<GtkWidget>] = []
        if kosul(kok) { sonuc.append(kok) }
        var cocuk = gtk_widget_get_first_child(kok)
        while let mevcut = cocuk {
            sonuc.append(contentsOf: widgetleriTopla(mevcut, kosul))
            cocuk = gtk_widget_get_next_sibling(mevcut)
        }
        return sonuc
    }

    private func diyalogBul(baslik: String, anaPencere: UnsafeMutablePointer<GtkWidget>) -> UnsafeMutablePointer<GtkWidget>? {
        guard let model = gtk_window_get_toplevels() else { return nil }
        var bulunan: UnsafeMutablePointer<GtkWidget>?
        for i in 0..<g_list_model_get_n_items(model) {
            guard let oge = g_list_model_get_item(model, i) else { continue }
            defer { g_object_unref(oge) }
            let pencere = oge.assumingMemoryBound(to: GtkWidget.self)
            if pencere != anaPencere,
               gtk_window_get_title(nd_window(pencere)).map({ String(cString: $0) }) == baslik {
                bulunan = pencere
                break
            }
        }
        return bulunan
    }

    private func tikla(_ dugme: UnsafeMutablePointer<GtkWidget>) {
        var deger = GValue()
        g_value_init(&deger, gtk_button_get_type())
        g_value_set_object(&deger, UnsafeMutableRawPointer(dugme))
        g_signal_emitv(&deger, g_signal_lookup("clicked", gtk_button_get_type()), 0, nil)
        g_value_unset(&deger)
    }

    private func hataMetni(_ etiket: UnsafeMutablePointer<GtkWidget>) -> String {
        gtk_label_get_text(nd_label(etiket)).map { String(cString: $0) } ?? ""
    }

    /// Odak, alanın kendisinde ya da GtkEntry'nin iç metin öğesinde olabilir.
    private func odaktaMi(_ alan: UnsafeMutablePointer<GtkWidget>, _ kok: UnsafeMutablePointer<GtkWidget>) -> Bool {
        guard let odak = gtk_window_get_focus(nd_window(kok)) else { return false }
        var mevcut: UnsafeMutablePointer<GtkWidget>? = odak
        while let simdi = mevcut {
            if simdi == alan { return true }
            mevcut = gtk_widget_get_parent(simdi)
        }
        return false
    }

    private func seciminTamMetinOldugunuDenetle(_ alan: UnsafeMutablePointer<GtkWidget>, _ metin: String) {
        var bas: Int32 = 0, son: Int32 = 0
        XCTAssertNotEqual(gtk_editable_get_selection_bounds(OpaquePointer(alan), &bas, &son), 0, "Seçim olmalı")
        XCTAssertEqual(bas, 0)
        XCTAssertEqual(son, Int32(metin.unicodeScalars.count))
    }

    func testIkiTamsayiGirGecersizDegerleriHataEtiketiyleBildirir() throws {
        let (pencere, _, _, temizle) = try kurulum(icerik: "Not")
        defer { temizle() }
        var satirYanit: Int?, sutunYanit: Int?
        LinuxDiyalog.ikiTamsayiGir(ust: pencere.pencere, baslik: "Tablo Ekle", aciklama: "Tablo boyutunu girin.") {
            satirYanit = $0; sutunYanit = $1
        }
        olaylariIsle()
        defer {
            if let diyalog = diyalogBul(baslik: "Tablo Ekle", anaPencere: pencere.pencere) {
                gtk_window_destroy(nd_window(diyalog))
            }
        }
        let diyalog = try XCTUnwrap(diyalogBul(baslik: "Tablo Ekle", anaPencere: pencere.pencere))
        let girisler = widgetleriTopla(diyalog) { turuMu($0, gtk_entry_get_type()) }
        XCTAssertEqual(girisler.count, 2)
        guard girisler.count == 2 else { return }
        let (satirAlani, sutunAlani) = (girisler[0], girisler[1])
        let ekleDugmesi = try XCTUnwrap(widgetleriTopla(diyalog) {
            turuMu($0, gtk_button_get_type()) && gtk_button_get_label(UnsafeMutableRawPointer($0).assumingMemoryBound(to: GtkButton.self)).map({ String(cString: $0) }) == "Ekle"
        }.first)
        let hataEtiketi = try XCTUnwrap(widgetleriTopla(diyalog) {
            turuMu($0, gtk_label_get_type()) && gtk_widget_has_css_class($0, "error") != 0
        }.first)
        XCTAssertEqual(gtk_widget_get_visible(hataEtiketi), 0, "Hata etiketi başta gizli olmalı")

        gtk_editable_set_text(OpaquePointer(satirAlani), "abc")
        tikla(ekleDugmesi)
        olaylariIsle()
        XCTAssertNil(satirYanit)
        XCTAssertNotNil(diyalogBul(baslik: "Tablo Ekle", anaPencere: pencere.pencere), "Pencere açık kalmalı")
        XCTAssertNotEqual(gtk_widget_get_visible(hataEtiketi), 0, "Hata etiketi görünür olmalı")
        XCTAssertTrue(hataMetni(hataEtiketi).contains("Satır"), hataMetni(hataEtiketi))
        XCTAssertTrue(odaktaMi(satirAlani, diyalog), "Satır alanı odakta olmalı")
        seciminTamMetinOldugunuDenetle(satirAlani, "abc")

        gtk_editable_set_text(OpaquePointer(satirAlani), "4")
        olaylariIsle()
        XCTAssertEqual(gtk_widget_get_visible(hataEtiketi), 0, "Alan değişince hata gizlenmeli")

        gtk_editable_set_text(OpaquePointer(sutunAlani), "2.5")
        tikla(ekleDugmesi)
        olaylariIsle()
        XCTAssertNil(satirYanit)
        XCTAssertNotNil(diyalogBul(baslik: "Tablo Ekle", anaPencere: pencere.pencere))
        XCTAssertNotEqual(gtk_widget_get_visible(hataEtiketi), 0)
        XCTAssertTrue(hataMetni(hataEtiketi).contains("Sütun"), hataMetni(hataEtiketi))
        XCTAssertTrue(odaktaMi(sutunAlani, diyalog), "Sütun alanı odakta olmalı")
        seciminTamMetinOldugunuDenetle(sutunAlani, "2.5")

        gtk_editable_set_text(OpaquePointer(sutunAlani), "")
        olaylariIsle()
        XCTAssertEqual(gtk_widget_get_visible(hataEtiketi), 0, "Alan değişince hata gizlenmeli")
        tikla(ekleDugmesi)
        olaylariIsle()
        XCTAssertNil(satirYanit)
        XCTAssertNotEqual(gtk_widget_get_visible(hataEtiketi), 0)
        XCTAssertTrue(hataMetni(hataEtiketi).contains("Sütun"), hataMetni(hataEtiketi))

        gtk_editable_set_text(OpaquePointer(sutunAlani), "5")
        tikla(ekleDugmesi)
        olaylariIsle()
        XCTAssertEqual(satirYanit, 4)
        XCTAssertEqual(sutunYanit, 5)
        XCTAssertNil(diyalogBul(baslik: "Tablo Ekle", anaPencere: pencere.pencere))
    }
}
