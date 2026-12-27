import XCTest
import CGtk
import Foundation
import NotDefteriCekirdek
@testable import NotDefteriLinux

/// Etiket tablosundaki adları toplamak için kutu (C geri çağrısı yakalaması gerekir).
private final class TagKutusu { var adlar: [String] = [] }

private let tagToplaC: @convention(c) (UnsafeMutablePointer<GtkTextTag>?, gpointer?) -> Void = { tag, veri in
    guard let tag, let veri else { return }
    var v = GValue()
    g_value_init(&v, g_type_from_name("gchararray"))
    g_object_get_property(UnsafeMutableRawPointer(tag).assumingMemoryBound(to: GObject.self), "name", &v)
    defer { g_value_unset(&v) }
    if let ad = g_value_get_string(&v) {
        Unmanaged<TagKutusu>.fromOpaque(veri).takeUnretainedValue().adlar.append(String(cString: ad))
    }
}

/// "apply-tag" sinyallerinin kapsadığı UTF-16 aralıklarını sayar.
private final class ApplyTagSayaci {
    var araliklar: [(Int, Int)] = []
}

private let applyTagC: @convention(c) (gpointer?, UnsafeMutablePointer<GtkTextTag>?,
    UnsafeMutablePointer<GtkTextIter>?, UnsafeMutablePointer<GtkTextIter>?, gpointer?) -> Void = { _, _, bas, son, veri in
    guard let bas, let son, let veri else { return }
    Unmanaged<ApplyTagSayaci>.fromOpaque(veri).takeUnretainedValue().araliklar.append(
        (GtkKoprusu.utf16(bas.pointee), GtkKoprusu.utf16(son.pointee)))
}

private var anaDonguTikSayisi = 0

/// Arka plandan ana iş parçacığına gönderilen işleri `birak`a dek tutar; ana iş parçacığından
/// gelenler ve ilk `atla` gönderim bekletilmez. `beklet` açıksa gönderen arka plan işi de durur.
private final class ArkaPlanTutucu {
    private let kilit = NSLock()
    private let kapi = DispatchSemaphore(value: 0)
    private let beklet: Bool
    private var atla: Int
    private let asil = Platform.anaIsParcaciginda
    private var isler: [() -> Void] = []
    private var acik = false

    init(atla: Int = 0, beklet: Bool = false) { self.atla = atla; self.beklet = beklet }

    var sayi: Int { kilit.lock(); defer { kilit.unlock() }; return isler.count }

    func kur() {
        Platform.anaIsParcaciginda = { eylem in
            self.kilit.lock()
            guard !Thread.isMainThread, !self.acik else { self.kilit.unlock(); self.asil(eylem); return }
            if self.atla > 0 { self.atla -= 1; self.kilit.unlock(); self.asil(eylem); return }
            self.isler.append(eylem)
            self.kilit.unlock()
            if self.beklet { self.kapi.wait() }
        }
    }

    func birak() {
        kilit.lock()
        let bekleyen = isler
        isler = []
        acik = true
        kilit.unlock()
        for eylem in bekleyen { asil(eylem); if beklet { kapi.signal() } }
    }
}

/// Linux donma düzeltmeleri: kutu kenar kapsamı, pano HTML çevirisi, geçmiş önizlemesi.
/// Mutlak süre iddiası yoktur; geri alınırsa kalan aralık/özellik/yapışkanlık davranışı sınanır.
final class LinuxPerformansTestleri: XCTestCase {
    private var eskiAnaIsParcacigi: ((@escaping () -> Void) -> Void)?
    private var eskiZamanlayici: ((TimeInterval, @escaping () -> Void) -> () -> Void)?

    override func setUp() {
        super.setUp()
        eskiAnaIsParcacigi = Platform.anaIsParcaciginda
        eskiZamanlayici = Platform.zamanlayici
    }

    override func tearDown() {
        if let eskiAnaIsParcacigi { Platform.anaIsParcaciginda = eskiAnaIsParcacigi }
        if let eskiZamanlayici { Platform.zamanlayici = eskiZamanlayici }
        eskiAnaIsParcacigi = nil
        eskiZamanlayici = nil
        super.tearDown()
    }

    // MARK: Yardımcılar

    private func simdiMs() -> Double { ProcessInfo.processInfo.systemUptime * 1000 }

    private func pompala(_ ms: Double) {
        let son = simdiMs() + ms
        while simdiMs() < son {
            if GrafikTestOrtami.glibTuru() == 0 { usleep(300) }
        }
    }

    private func bosalt() {
        GrafikTestOrtami.glibDongusu()
    }

    @discardableResult
    private func bekle(saniye: Double = 20, kosul: () -> Bool) -> Bool {
        let son = simdiMs() + saniye * 1000
        while simdiMs() < son {
            if kosul() { return true }
            if GrafikTestOrtami.glibTuru() == 0 { usleep(500) }
        }
        return kosul()
    }

    private func kurulum(_ metin: String) throws -> (pencere: LinuxPencere, editor: LinuxEditor, url: URL, temizle: () -> Void) {
        try XCTSkipUnless(GrafikTestOrtami.hazir, "GTK grafik ekranı yok.")
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NOTDEFTERI_KOK"]?.hasPrefix("/tmp/") == true,
                          "Bütünleşme testi sentetik NOTDEFTERI_KOK gerektirir.")
        GtkKoprusu.platformuKur()
        let kimlik = "org.notdefteri.Performans.t" + UUID().uuidString.replacingOccurrences(of: "-", with: "")
        let uygulama = try XCTUnwrap(gtk_application_new(kimlik, GApplicationFlags(rawValue: 1 << 5)))
        XCTAssertNotEqual(g_application_register(UnsafeMutableRawPointer(uygulama).assumingMemoryBound(to: GApplication.self), nil, nil), 0)
        let pencere = LinuxPencere(uygulama: uygulama)
        let editor = LinuxEditor(pencere: pencere)
        pencere.editor = editor
        LinuxGorseller.kur(pencere: pencere, editor: editor)
        LinuxTablolar.kur(editor: editor)
        LinuxKodVeUyari.kur(pencere: pencere, editor: editor)
        LinuxKatlama.kur(pencere: pencere, editor: editor)
        let klasor = notlarKlasoru().appendingPathComponent("Performans-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: klasor, withIntermediateDirectories: true)
        let url = klasor.appendingPathComponent("index.md")
        try metin.write(to: url, atomically: true, encoding: .utf8)
        gtk_window_present(nd_window(pencere.pencere))
        var acildi = false
        editor.notuAc(url) { acildi = $0 }
        XCTAssertTrue(bekle(saniye: 20) { acildi }, "Not açılamadı")
        pompala(300)
        gtk_widget_grab_focus(editor.metinGorunumu)
        let temizle: () -> Void = {
            gtk_window_destroy(nd_window(pencere.pencere))
            GrafikTestOrtami.glibDongusu()
            g_object_unref(UnsafeMutableRawPointer(uygulama))
            try? FileManager.default.removeItem(at: klasor)
        }
        return (pencere, editor, url, temizle)
    }

    private func yapistirGonder(_ w: UnsafeMutablePointer<GtkWidget>) {
        var d = GValue()
        g_value_init(&d, gtk_text_view_get_type())
        g_value_set_object(&d, UnsafeMutableRawPointer(w))
        g_signal_emitv(&d, g_signal_lookup("paste-clipboard", gtk_text_view_get_type()), 0, nil)
        g_value_unset(&d)
    }

    private func panoyaYaz(_ gorunum: UnsafeMutablePointer<GtkWidget>, _ metin: String, mime: String) throws {
        let pano = try XCTUnwrap(gtk_widget_get_clipboard(gorunum))
        let baytlar = Array(metin.utf8)
        let b = try XCTUnwrap(baytlar.withUnsafeBytes { g_bytes_new($0.baseAddress, gsize($0.count)) })
        let saglayici = try XCTUnwrap(gdk_content_provider_new_for_bytes(mime, b))
        gdk_clipboard_set_content(pano, saglayici)
        pompala(50)
    }

    private func panoyaHTMLYaz(_ editor: LinuxEditor, _ html: String) throws {
        try panoyaYaz(editor.metinGorunumu, html, mime: "text/html")
    }

    private func panoyaDuzYaz(_ editor: LinuxEditor, _ metin: String) throws {
        try panoyaYaz(editor.metinGorunumu, metin, mime: "text/plain;charset=utf-8")
    }

    private func imleciKoy(_ editor: LinuxEditor, _ konum: Int) {
        LinuxMetinDonusumu.secimiAyarla(editor.tampon, NSRange(location: konum, length: 0))
    }

    private func konumBul(_ editor: LinuxEditor, _ parca: String) throws -> Int {
        let r = (editor.belge.string as NSString).range(of: parca)
        XCTAssertNotEqual(r.location, NSNotFound, "Bulunamadı: \(parca), belge: \(editor.belge.string.prefix(200))")
        return r.location
    }

    private func belgeIcerir(_ editor: LinuxEditor, _ parca: String) -> Bool {
        (editor.belge.string as NSString).range(of: parca).location != NSNotFound
    }

    /// Belgenin adaptör etiketleri taze `yukle` tamponundakiyle aynı mı; ilk farkı döner.
    private func etiketUyusmazligi(tampon: UnsafeMutablePointer<GtkTextBuffer>, belge: NSAttributedString) -> String? {
        let taze = gtk_text_buffer_new(nil)!
        defer { g_object_unref(UnsafeMutableRawPointer(taze)) }
        GtkKoprusu.konumOnbelleginiKur(taze)
        let adaptor2 = LinuxBelgeAdaptoru(tampon: taze)
        adaptor2.yukle(NSAttributedString(attributedString: belge))
        let tablo2 = gtk_text_buffer_get_tag_table(taze)!
        let kutu = TagKutusu()
        gtk_text_tag_table_foreach(tablo2, tagToplaC, Unmanaged.passUnretained(kutu).toOpaque())
        let tablo1 = gtk_text_buffer_get_tag_table(tampon)!
        let ns = belge.string as NSString
        for konum in 0..<ns.length {
            var i1 = GtkKoprusu.iter(tampon, utf16: konum)
            var i2 = GtkKoprusu.iter(taze, utf16: konum)
            func farkli(_ ilk: Bool) -> [String] {
                kutu.adlar.filter { ad in
                    guard let t2 = gtk_text_tag_table_lookup(tablo2, ad), let t1 = gtk_text_tag_table_lookup(tablo1, ad) else { return false }
                    let a = gtk_text_iter_has_tag(&i1, t1) != 0
                    let b = gtk_text_iter_has_tag(&i2, t2) != 0
                    return ilk ? a && !b : b && !a
                }
            }
            let fark1 = farkli(true), fark2 = farkli(false)
            if !fark1.isEmpty || !fark2.isEmpty {
                let baslangic = max(0, konum - 12)
                let parca = ns.substring(with: NSRange(location: baslangic, length: min(24, ns.length - baslangic)))
                return "konum \(konum) yakın=\(parca.debugDescription) editörde=\(fark1) tazede=\(fark2)"
            }
        }
        return nil
    }

    private func adaptorKur(_ metin: String) -> (tampon: UnsafeMutablePointer<GtkTextBuffer>, adaptor: LinuxBelgeAdaptoru) {
        let tampon = gtk_text_buffer_new(nil)!
        GtkKoprusu.konumOnbelleginiKur(tampon)
        let adaptor = LinuxBelgeAdaptoru(tampon: tampon)
        adaptor.yukle(markdowndenAttributedStringUret(metin))
        return (tampon, adaptor)
    }

    private func adaptoruDenetle(_ ad: String, tampon: UnsafeMutablePointer<GtkTextBuffer>, adaptor: LinuxBelgeAdaptoru) {
        if let fark = etiketUyusmazligi(tampon: tampon, belge: adaptor.belge) {
            XCTFail("\(ad): \(fark)\nbelge=\(adaptor.belge.string.debugDescription)")
        }
    }

    private func degistirBul(_ adaptor: LinuxBelgeAdaptoru, _ bulunacak: String,
                              ile yeni: NSAttributedString) -> Bool {
        let ns = adaptor.belge.string as NSString
        let r = ns.range(of: bulunacak)
        guard r.location != NSNotFound else { return false }
        adaptor.degistir(r, ile: yeni)
        return true
    }

    private func degerSer(_ v: Any) -> String {
        if let d = v as? [AnyHashable: Any] {
            return "{" + d.keys.sorted { String(describing: $0) < String(describing: $1) }
                .map { "\(String(describing: $0))=\(degerSer(d[$0]!))" }.joined(separator: ",") + "}"
        }
        if let d = v as? [String: String] {
            return "{" + d.keys.sorted().map { "\($0)=\(d[$0]!)" }.joined(separator: ",") + "}"
        }
        // macOS NSNumber köprüsü Bool/Double değerleri 1/0/24 diye yazar; Linux ile aynı
        // gösterimi koru (true/false, 24.0). CoreFoundation yalnızca macOS'ta var.
        #if os(macOS)
        if type(of: v) == Bool.self, let b = v as? Bool { return b ? "true" : "false" }
        if type(of: v) == Double.self, let d = v as? Double { return "\(d)" }
        if let sayi = v as? NSNumber {
            if CFGetTypeID(sayi) == CFBooleanGetTypeID() { return sayi.boolValue ? "true" : "false" }
            let tur = String(cString: sayi.objCType)
            if tur == "d" || tur == "f" { return "\(sayi.doubleValue)" }
            return "\(sayi.int64Value)"
        }
        #endif
        return String(describing: v)
    }

    /// (Metin, öznitelik parçalarının) deterministik özeti.
    private func ozetle(_ s: NSAttributedString) -> String {
        var runs: [String] = []
        if s.length > 0 {
            s.enumerateAttributes(in: NSRange(location: 0, length: s.length)) { o, r, _ in
                let attrs = o.keys.sorted { $0.rawValue < $1.rawValue }
                    .map { "\($0.rawValue)=\(degerSer(o[$0]!))" }.joined(separator: ",")
                runs.append("\(r.location)+\(r.length)[\(attrs)]")
            }
        }
        return "TEXT<<<\(s.string)>>>\n" + runs.joined(separator: "\n")
    }

    private func kapsananParagrafSayisi(_ araliklar: [(Int, Int)], metin: NSString) -> Int {
        guard !araliklar.isEmpty, metin.length > 0 else { return 0 }
        var sayi = 0
        var konum = 0
        while konum < metin.length {
            let p = metin.paragraphRange(for: NSRange(location: konum, length: 0))
            guard p.length > 0 else { break }
            if araliklar.contains(where: { $0.0 < NSMaxRange(p) && $0.1 > p.location }) { sayi += 1 }
            konum = NSMaxRange(p)
        }
        return sayi
    }

    private func applyTagSayaciniBagla(_ tampon: UnsafeMutablePointer<GtkTextBuffer>) -> ApplyTagSayaci {
        let sayac = ApplyTagSayaci()
        g_signal_connect_data(UnsafeMutableRawPointer(tampon), "apply-tag",
                              unsafeBitCast(applyTagC, to: GCallback.self),
                              Unmanaged.passRetained(sayac).toOpaque(),
                              { veri, _ in if let veri { Unmanaged<ApplyTagSayaci>.fromOpaque(veri).release() } },
                              GConnectFlags(rawValue: 0))
        return sayac
    }

    // MARK: 1) Kutu kenar kapsamı

    func testKodBlogundaYazmaKapsamiBirKacParagraflaSinirli() throws {
        let satirlar = (0..<2000).map { "let deger\($0) = islev\($0) // yorum" }
        let metin = "Önce\n\n```swift\n" + satirlar.joined(separator: "\n") + "\n```\n\nSonra\n"
        let (_, editor, _, temizle) = try kurulum(metin)
        defer { temizle() }
        pompala(400)
        bosalt()
        let sayac = applyTagSayaciniBagla(editor.tampon)
        for hedef in ["deger1000 ", "deger0 ", "deger1999 "] {
            let konum = try konumBul(editor, hedef) + 3
            imleciKoy(editor, konum)
            // Önceki tuşun gecikmeli sözdizimi boyaması bitene dek bekle (sinyal sayısı sakinleşince).
            var oncekiSayi = -1
            for _ in 0..<40 {
                pompala(100)
                bosalt()
                if sayac.araliklar.count == oncekiSayi { break }
                oncekiSayi = sayac.araliklar.count
            }
            sayac.araliklar.removeAll()
            gtk_text_buffer_insert_interactive_at_cursor(editor.tampon, "x", -1, 1)
            // Eşzamanlı katkı bu çağrıda biter; 0,15 sn'lik sözdizimi boyaması ölçüm dışıdır.
            bosalt()
            let ns = editor.belge.string as NSString
            let sayi = kapsananParagrafSayisi(sayac.araliklar, metin: ns)
            XCTAssertFalse(sayac.araliklar.isEmpty, "apply-tag satın alınamadı (\(hedef))")
            XCTAssertLessThanOrEqual(sayi, 6,
                                     "Yazma \(hedef): \(sayi) paragraf etiketlendi; aralıklar \(sayac.araliklar.prefix(5))")
            pompala(300)
            bosalt()
            sayac.araliklar.removeAll()
        }
    }

    func testKenarEtiketleriYonlendirilmisDegisikliklerdeAyni() throws {
        // Kutunun ortası düz metinle bölünür: iki yeni kenar da tazelenmeli.
        do {
            let (tampon, adaptor) = adaptorKur("Önce\n\n```swift\nkod bir\nkod iki\nkod üç\nkod dört\n```\n\nSonra\n")
            defer { g_object_unref(UnsafeMutableRawPointer(tampon)) }
            XCTAssertTrue(degistirBul(adaptor, "kod iki\n", ile: NSAttributedString(string: "bölme düz\n")))
            adaptoruDenetle("kutu ortası bölme", tampon: tampon, adaptor: adaptor)
        }
        // İki kutu arasındaki düz satır silinir: kutular bitişir.
        do {
            let (tampon, adaptor) = adaptorKur("```swift\nbirinci bir\nbirinci iki\n```\n\nara düz\n\n```swift\nikinci bir\nikinci iki\n```\n")
            defer { g_object_unref(UnsafeMutableRawPointer(tampon)) }
            XCTAssertTrue(degistirBul(adaptor, "ara düz\n\n", ile: NSAttributedString(string: "")))
            adaptoruDenetle("iki kutu birleşme (silme)", tampon: tampon, adaptor: adaptor)
        }
        // İki kutu arasındaki düz satır kod özniteliğiyle değişir.
        do {
            let (tampon, adaptor) = adaptorKur("```swift\nbirinci bir\nbirinci iki\n```\n\nara düz\n\n```swift\nikinci bir\nikinci iki\n```\n")
            defer { g_object_unref(UnsafeMutableRawPointer(tampon)) }
            let ns = adaptor.belge.string as NSString
            let kutuKonum = try XCTUnwrap(ns.range(of: "birinci bir").location == NSNotFound ? nil : ns.range(of: "birinci bir").location)
            let sozluk = try XCTUnwrap(adaptor.belge.attribute(kKodBloguAnahtari, at: kutuKonum, effectiveRange: nil) as? [String: String])
            XCTAssertTrue(degistirBul(adaptor, "ara düz\n",
                                      ile: NSAttributedString(string: "ara kod\n", attributes: [kKodBloguAnahtari: sozluk])))
            adaptoruDenetle("iki kutu birleşme (koda çevirme)", tampon: tampon, adaptor: adaptor)
        }
        // İlk ve son satır silinir; sınır paragrafları kenarları devralır.
        do {
            let (tampon, adaptor) = adaptorKur("```swift\nilk satır\norta satır\nson satır\n```\n")
            defer { g_object_unref(UnsafeMutableRawPointer(tampon)) }
            XCTAssertTrue(degistirBul(adaptor, "ilk satır\n", ile: NSAttributedString(string: "")))
            adaptoruDenetle("ilk satır silme", tampon: tampon, adaptor: adaptor)
            XCTAssertTrue(degistirBul(adaptor, "son satır\n", ile: NSAttributedString(string: "")))
            adaptoruDenetle("son satır silme", tampon: tampon, adaptor: adaptor)
        }
        // Kutunun önüne boş satır eklenir.
        do {
            let (tampon, adaptor) = adaptorKur("Önce düz\n\n```swift\nkod bir\nkod iki\n```\n")
            defer { g_object_unref(UnsafeMutableRawPointer(tampon)) }
            let ns = adaptor.belge.string as NSString
            let r = try XCTUnwrap(ns.range(of: "kod bir").location == NSNotFound ? nil : ns.range(of: "kod bir"))
            adaptor.degistir(NSRange(location: r.location, length: 0), ile: NSAttributedString(string: "\n"))
            adaptoruDenetle("boş satır ekleme", tampon: tampon, adaptor: adaptor)
        }
        // Kod kutusu düz metne döner.
        do {
            let (tampon, adaptor) = adaptorKur("```swift\nkod bir\nkod iki\n```\n\n> [!💡 mavi] uyarı bir\n> uyarı iki\n")
            defer { g_object_unref(UnsafeMutableRawPointer(tampon)) }
            // Belge metninde çit satırları yoktur; kod gövde paragrafları düz metne döner.
            XCTAssertTrue(degistirBul(adaptor, "kod bir\nkod iki\n",
                                      ile: NSAttributedString(string: "kod bir\nkod iki\n")))
            adaptoruDenetle("koddan metne", tampon: tampon, adaptor: adaptor)
        }
        // Düz paragraf koda döner.
        do {
            let (tampon, adaptor) = adaptorKur("düz hedef\n\n```swift\nkod bir\nkod iki\n```\n")
            defer { g_object_unref(UnsafeMutableRawPointer(tampon)) }
            let ns = adaptor.belge.string as NSString
            let kutuKonum = try XCTUnwrap(ns.range(of: "kod bir").location == NSNotFound ? nil : ns.range(of: "kod bir").location)
            let oz = adaptor.belge.attributes(at: kutuKonum, effectiveRange: nil)
            XCTAssertTrue(degistirBul(adaptor, "düz hedef\n",
                                      ile: NSAttributedString(string: "kod hedef\n", attributes: oz)))
            adaptoruDenetle("metinden koda", tampon: tampon, adaptor: adaptor)
        }
        // Uyarı kutusu ortasında bölünür ve ilk satırı silinir.
        do {
            let (tampon, adaptor) = adaptorKur("> [!💡 mavi] uyarı bir\n> uyarı iki\n> uyarı üç\n\nSonra\n")
            defer { g_object_unref(UnsafeMutableRawPointer(tampon)) }
            XCTAssertTrue(degistirBul(adaptor, "uyarı iki\n", ile: NSAttributedString(string: "uyarı düz\n")))
            adaptoruDenetle("uyarı bölme", tampon: tampon, adaptor: adaptor)
            XCTAssertTrue(degistirBul(adaptor, "uyarı bir\n", ile: NSAttributedString(string: "")))
            adaptoruDenetle("uyarı ilk satır silme", tampon: tampon, adaptor: adaptor)
        }
    }

    /// Sabit tohumlu rastgele düzenleme dizisi (ekle/sil/böl/sınır sil/geri al/yinele);
    /// her denetimde adaptör etiketleri taze `yukle` ile aynı olmalı.
    func testKenarEtiketleriRastgeleDuzenlemedeTazeYukleyleAyni() throws {
        let metin = "Başlangıç düz paragraf.\n\n```swift\nlet a = 1\n\nlet b = 2\nlet c = 3\n```\n\nAra düz satır.\n\n> [!💡 mavi] uyarı başlığı\n> uyarı gövdesi bir\n> uyarı gövdesi iki\n\nSon düz paragraf.\n\n```\nkapalı bir\nkod iki\n\nkod dört\n```\n\nKuyruk.\n"
        let (_, editor, _, temizle) = try kurulum(metin)
        defer { temizle() }
        let tampon = editor.tampon
        var tohum: UInt64 = 0x243F6A8885A308D3
        func rastgele(_ sinir: Int) -> Int {
            tohum = tohum &* 6364136223846793005 &+ 1442695040888963407
            return sinir > 0 ? Int((tohum >> 33) % UInt64(sinir)) : 0
        }
        func sil(_ aralik: NSRange) {
            var (b, s) = GtkKoprusu.iterler(tampon, aralik, metin: editor.belge.string as NSString)
            gtk_text_buffer_delete(tampon, &b, &s)
        }
        var gunluk: [String] = []
        var bitti = false
        for adim in 0..<140 {
            let uzunluk = editor.belge.length
            switch rastgele(8) {
            case 0:
                let loc = rastgele(uzunluk + 1)
                imleciKoy(editor, loc)
                gtk_text_buffer_insert_interactive_at_cursor(tampon, "x", -1, 1)
                gunluk.append("\(adim):ekle x@\(loc)")
            case 1:
                let loc = rastgele(uzunluk + 1)
                let parca = ["ab", "\n", " ", "\n\n", "yeni"][rastgele(5)]
                imleciKoy(editor, loc)
                gtk_text_buffer_insert_interactive_at_cursor(tampon, parca, -1, 1)
                gunluk.append("\(adim):ekle \(parca.debugDescription)@\(loc)")
            case 2:
                if uzunluk > 0 {
                    let loc = 1 + rastgele(uzunluk)
                    sil(NSRange(location: loc - 1, length: 1))
                    gunluk.append("\(adim):silgeri@\(loc)")
                }
            case 3:
                if uzunluk > 0 {
                    let loc = rastgele(uzunluk)
                    let len = 1 + rastgele(min(12, uzunluk - loc))
                    sil(NSRange(location: loc, length: len))
                    gunluk.append("\(adim):sil \(len)@\(loc)")
                }
            case 4:
                let loc = rastgele(uzunluk + 1)
                imleciKoy(editor, loc)
                gtk_text_buffer_insert_interactive_at_cursor(tampon, "\n", -1, 1)
                gunluk.append("\(adim):bol@\(loc)")
            case 5:
                let ns = editor.belge.string as NSString
                let yeniler = (0..<ns.length).filter { ns.character(at: $0) == 10 }
                if !yeniler.isEmpty {
                    let loc = yeniler[rastgele(yeniler.count)]
                    sil(NSRange(location: loc, length: 1))
                    gunluk.append("\(adim):sinirSil@\(loc)")
                }
            case 6:
                editor.geriAlIstendi(ileri: false)
                gunluk.append("\(adim):geriAl")
            default:
                editor.geriAlIstendi(ileri: true)
                gunluk.append("\(adim):yinele")
            }
            bosalt()
            if adim % 10 == 9 {
                if let fark = etiketUyusmazligi(tampon: tampon, belge: editor.belge) {
                    XCTFail("adım \(adim): \(fark)\ngünlük: \(gunluk.suffix(20).joined(separator: ", "))\nbelge=\(editor.belge.string.debugDescription)")
                    bitti = true
                    break
                }
            }
            if editor.belge.length == 0 { break }
        }
        if !bitti, let fark = etiketUyusmazligi(tampon: tampon, belge: editor.belge) {
            XCTFail("son: \(fark)\ngünlük: \(gunluk.suffix(20).joined(separator: ", "))\nbelge=\(editor.belge.string.debugDescription)")
        }
    }

    // MARK: 2) HTML çevirisi

    /// Beklenen özetler düzeltme öncesi (eski) çeviriciden üretildi; çıktı birebir aynı kalmalı.
    func testHTMLCeviriciEskiCiktiylaAyni() {
        let cases: [(String, String, Bool, String)] = [
            ("liste", "<ul><li>bir<ul><li>ic bir</li><li>ic iki</li></ul></li><li>iki</li></ul><ol start=\"3\"><li>uc</li><li value=\"9\">dokuz</li><li>on</li></ol>", false, #"""
TEXT<<<•	bir
•	ic bir
•	ic iki
•	iki
3.	uc
9.	dokuz
10.	on
>>>
0+2[blokIsareti=true,metinBlogu={devam=false,emoji=💡,numara=1,renk=sarı,seviye=0,tamamlandi=false,tur=madde,uyariKimligi=},paragrafGeometrisi={enAzSatirYuksekligi=0.0,govdeGirintisi=24.0,ilkSatirGirintisi=0.0,isaretEnAzGenisligi=24.0,isaretSonuBoslugu=8.0,numaraMetni=,paragrafBoslugu=0.0,sekmeAraligi=24.0}]
2+4[metinBlogu={devam=false,emoji=💡,numara=1,renk=sarı,seviye=0,tamamlandi=false,tur=madde,uyariKimligi=},paragrafGeometrisi={enAzSatirYuksekligi=0.0,govdeGirintisi=24.0,ilkSatirGirintisi=0.0,isaretEnAzGenisligi=24.0,isaretSonuBoslugu=8.0,numaraMetni=,paragrafBoslugu=0.0,sekmeAraligi=24.0}]
6+2[blokIsareti=true,metinBlogu={devam=false,emoji=💡,numara=1,renk=sarı,seviye=1,tamamlandi=false,tur=madde,uyariKimligi=},paragrafGeometrisi={enAzSatirYuksekligi=0.0,govdeGirintisi=48.0,ilkSatirGirintisi=24.0,isaretEnAzGenisligi=24.0,isaretSonuBoslugu=8.0,numaraMetni=,paragrafBoslugu=0.0,sekmeAraligi=24.0}]
8+7[metinBlogu={devam=false,emoji=💡,numara=1,renk=sarı,seviye=1,tamamlandi=false,tur=madde,uyariKimligi=},paragrafGeometrisi={enAzSatirYuksekligi=0.0,govdeGirintisi=48.0,ilkSatirGirintisi=24.0,isaretEnAzGenisligi=24.0,isaretSonuBoslugu=8.0,numaraMetni=,paragrafBoslugu=0.0,sekmeAraligi=24.0}]
15+2[blokIsareti=true,metinBlogu={devam=false,emoji=💡,numara=2,renk=sarı,seviye=1,tamamlandi=false,tur=madde,uyariKimligi=},paragrafGeometrisi={enAzSatirYuksekligi=0.0,govdeGirintisi=48.0,ilkSatirGirintisi=24.0,isaretEnAzGenisligi=24.0,isaretSonuBoslugu=8.0,numaraMetni=,paragrafBoslugu=0.0,sekmeAraligi=24.0}]
17+7[metinBlogu={devam=false,emoji=💡,numara=2,renk=sarı,seviye=1,tamamlandi=false,tur=madde,uyariKimligi=},paragrafGeometrisi={enAzSatirYuksekligi=0.0,govdeGirintisi=48.0,ilkSatirGirintisi=24.0,isaretEnAzGenisligi=24.0,isaretSonuBoslugu=8.0,numaraMetni=,paragrafBoslugu=0.0,sekmeAraligi=24.0}]
24+2[blokIsareti=true,metinBlogu={devam=false,emoji=💡,numara=2,renk=sarı,seviye=0,tamamlandi=false,tur=madde,uyariKimligi=},paragrafGeometrisi={enAzSatirYuksekligi=0.0,govdeGirintisi=24.0,ilkSatirGirintisi=0.0,isaretEnAzGenisligi=24.0,isaretSonuBoslugu=8.0,numaraMetni=,paragrafBoslugu=0.0,sekmeAraligi=24.0}]
26+4[metinBlogu={devam=false,emoji=💡,numara=2,renk=sarı,seviye=0,tamamlandi=false,tur=madde,uyariKimligi=},paragrafGeometrisi={enAzSatirYuksekligi=0.0,govdeGirintisi=24.0,ilkSatirGirintisi=0.0,isaretEnAzGenisligi=24.0,isaretSonuBoslugu=8.0,numaraMetni=,paragrafBoslugu=0.0,sekmeAraligi=24.0}]
30+3[blokIsareti=true,metinBlogu={devam=false,emoji=💡,numara=3,renk=sarı,seviye=0,tamamlandi=false,tur=numarali,uyariKimligi=},paragrafGeometrisi={enAzSatirYuksekligi=0.0,govdeGirintisi=24.0,ilkSatirGirintisi=0.0,isaretEnAzGenisligi=24.0,isaretSonuBoslugu=8.0,numaraMetni=3.,paragrafBoslugu=0.0,sekmeAraligi=24.0}]
33+3[metinBlogu={devam=false,emoji=💡,numara=3,renk=sarı,seviye=0,tamamlandi=false,tur=numarali,uyariKimligi=},paragrafGeometrisi={enAzSatirYuksekligi=0.0,govdeGirintisi=24.0,ilkSatirGirintisi=0.0,isaretEnAzGenisligi=24.0,isaretSonuBoslugu=8.0,numaraMetni=3.,paragrafBoslugu=0.0,sekmeAraligi=24.0}]
36+3[blokIsareti=true,metinBlogu={devam=false,emoji=💡,numara=9,renk=sarı,seviye=0,tamamlandi=false,tur=numarali,uyariKimligi=},paragrafGeometrisi={enAzSatirYuksekligi=0.0,govdeGirintisi=24.0,ilkSatirGirintisi=0.0,isaretEnAzGenisligi=24.0,isaretSonuBoslugu=8.0,numaraMetni=9.,paragrafBoslugu=0.0,sekmeAraligi=24.0}]
39+6[metinBlogu={devam=false,emoji=💡,numara=9,renk=sarı,seviye=0,tamamlandi=false,tur=numarali,uyariKimligi=},paragrafGeometrisi={enAzSatirYuksekligi=0.0,govdeGirintisi=24.0,ilkSatirGirintisi=0.0,isaretEnAzGenisligi=24.0,isaretSonuBoslugu=8.0,numaraMetni=9.,paragrafBoslugu=0.0,sekmeAraligi=24.0}]
45+4[blokIsareti=true,metinBlogu={devam=false,emoji=💡,numara=10,renk=sarı,seviye=0,tamamlandi=false,tur=numarali,uyariKimligi=},paragrafGeometrisi={enAzSatirYuksekligi=0.0,govdeGirintisi=24.0,ilkSatirGirintisi=0.0,isaretEnAzGenisligi=24.0,isaretSonuBoslugu=8.0,numaraMetni=10.,paragrafBoslugu=0.0,sekmeAraligi=24.0}]
49+3[metinBlogu={devam=false,emoji=💡,numara=10,renk=sarı,seviye=0,tamamlandi=false,tur=numarali,uyariKimligi=},paragrafGeometrisi={enAzSatirYuksekligi=0.0,govdeGirintisi=24.0,ilkSatirGirintisi=0.0,isaretEnAzGenisligi=24.0,isaretSonuBoslugu=8.0,numaraMetni=10.,paragrafBoslugu=0.0,sekmeAraligi=24.0}]
"""#),
            ("prebr", "<p>önce<br>sonra</p><pre>satır  bir\n  girinti\n\nson</pre>sonrası", false, #"""
TEXT<<<önce
sonra
satır  bir
  girinti

son
sonrası>>>
0+44[]
"""#),
            ("varlik", "<p>a &amp; b &lt;x&gt; &quot;q&quot; &apos;a&apos; &nbsp;boşluk &#305; &#x130; &copy; &unknown; &amp</p>", false, #"""
TEXT<<<a & b <x> "q" 'a' boşluk ı İ © &unknown; &amp
>>>
0+46[]
"""#),
            ("stil", "<p><span style=\"font-weight:700\">kalın</span> <span style=\"font-style:italic\">italik</span> <span style=\"font-size:18px\">büyük</span> <b>bold <i>both</i></b></p>", false, #"""
TEXT<<<kalın italik büyük bold both
>>>
0+5[kalin=true]
5+1[]
6+6[italik=true]
12+7[]
19+5[kalin=true]
24+4[italik=true,kalin=true]
28+1[]
"""#),
            ("bozuk", "<div><p>metin <b>kalın</div>sonra</b> dış <span>yarım</p>kapanışsız", false, #"""
TEXT<<<metin kalın
sonra dış yarımkapanışsız>>>
0+6[]
6+6[kalin=true]
12+25[]
"""#),
            ("bosluk", "<p>  çok   boşluk\n\t burada  </p>  <p> ikinci\tparagraf </p>", false, #"""
TEXT<<<çok boşluk burada
ikinci paragraf
>>>
0+34[]
"""#),
            ("emoji", "<p>Emoji 😀 ve 🇹🇷 bayrak ğüşiöç İ</p>", false, #"""
TEXT<<<Emoji 😀 ve 🇹🇷 bayrak ğüşiöç İ
>>>
0+33[]
"""#),
            ("crlf", "<p>bir</p>\r\n<p>iki</p>\r<p>üç</p>", false, #"""
TEXT<<<bir
iki
üç
>>>
0+11[]
"""#),
            ("precrlf", "<pre>bir\r\niki\r\n</pre><p>üç\r\ndört</p><pre>x\r\n</pre>son", false, "TEXT<<<bir\niki\n\nüç dört\nx\n\nson>>>\n0+23[]"),
            ("precrlfascii", "<pre>bir\r\niki\r\n</pre><p>uc\r\ndort</p><pre>x\r\n</pre>son", false, "TEXT<<<bir\niki\n\nuc dort\nx\n\nson>>>\n0+23[]"),
            ("bolunmuscr", "<pre>a\r</pre><p>b</p>", false, "TEXT<<<a\n\nb\n>>>\n0+5[]"),
            ("bolunmuscrbosluk", "<pre>a\r</pre>  b", false, "TEXT<<<a\n b>>>\n0+4[]"),
            ("birlesenbosluk", "<p>a  \u{0301}b</p>", false, "TEXT<<<a \u{0301}b\n>>>\n0+5[]"),
            ("baslikbag", "<h2>Başlık</h2><p><a href=\"https://ornek.com/x?a=1&amp;b=2\">bağ</a> <a href=\"javascript:alert(1)\">kötü</a></p>", false, #"""
TEXT<<<Başlık
bağ kötü
>>>
0+7[baslikSeviyesi=2,kalin=true]
7+3[baglantiURL=https://ornek.com/x?a=1&b=2]
10+6[]
"""#),
            ("kaynakliste", "<ul><li>bir</li><li>iki</li></ul><h3>Kaynak başlık</h3>", true, #"""
TEXT<<<•	bir
•	iki
Kaynak başlık
>>>
0+2[blokIsareti=true,metinBlogu={devam=false,emoji=💡,numara=1,renk=sarı,seviye=0,tamamlandi=false,tur=madde,uyariKimligi=},paragrafGeometrisi={enAzSatirYuksekligi=0.0,govdeGirintisi=24.0,ilkSatirGirintisi=0.0,isaretEnAzGenisligi=24.0,isaretSonuBoslugu=8.0,numaraMetni=,paragrafBoslugu=0.0,sekmeAraligi=24.0}]
2+4[metinBlogu={devam=false,emoji=💡,numara=1,renk=sarı,seviye=0,tamamlandi=false,tur=madde,uyariKimligi=},paragrafGeometrisi={enAzSatirYuksekligi=0.0,govdeGirintisi=24.0,ilkSatirGirintisi=0.0,isaretEnAzGenisligi=24.0,isaretSonuBoslugu=8.0,numaraMetni=,paragrafBoslugu=0.0,sekmeAraligi=24.0}]
6+2[blokIsareti=true,metinBlogu={devam=false,emoji=💡,numara=2,renk=sarı,seviye=0,tamamlandi=false,tur=madde,uyariKimligi=},paragrafGeometrisi={enAzSatirYuksekligi=0.0,govdeGirintisi=24.0,ilkSatirGirintisi=0.0,isaretEnAzGenisligi=24.0,isaretSonuBoslugu=8.0,numaraMetni=,paragrafBoslugu=0.0,sekmeAraligi=24.0}]
8+4[metinBlogu={devam=false,emoji=💡,numara=2,renk=sarı,seviye=0,tamamlandi=false,tur=madde,uyariKimligi=},paragrafGeometrisi={enAzSatirYuksekligi=0.0,govdeGirintisi=24.0,ilkSatirGirintisi=0.0,isaretEnAzGenisligi=24.0,isaretSonuBoslugu=8.0,numaraMetni=,paragrafBoslugu=0.0,sekmeAraligi=24.0}]
12+14[baslikSeviyesi=3,kalin=true]
"""#),
        ]
        for (ad, html, kaynak, beklenen) in cases {
            XCTAssertEqual(ozetle(LinuxPanoHTML.cevir(html, kaynak: kaynak)), beklenen, ad)
        }
    }

    private func buyukHTML(_ bolumSayisi: Int, isaret: String) -> String {
        "<html><body>" + (0..<bolumSayisi).map { i in
            "<h2>Bölüm \(i)</h2><p>Metin <b>kalın \(i)</b> ve <i>italik</i> <a href=\"https://ornek.com/\(i)\">bağ</a> &amp; <span style=\"font-size:14px;font-weight:700\">biçimli \(isaret) ğüşiöç</span> yazı devam ediyor.</p><ul><li>bir</li><li>iki</li></ul>"
        }.joined() + "</body></html>"
    }

    func testBuyukHTMLAnaDonguyuDurdurmazVeKaydedilir() throws {
        let (_, editor, url, temizle) = try kurulum("Baş<<SON>>\n")
        defer { temizle() }
        imleciKoy(editor, try konumBul(editor, "<<SON>>"))
        let html = buyukHTML(1200, isaret: "işaretbuyuk")
        XCTAssertGreaterThanOrEqual(html.utf8.count, 16 * 1024)
        try panoyaHTMLYaz(editor, html)
        anaDonguTikSayisi = 0
        let kaynak = g_timeout_add_full(-100, 1, { _ in anaDonguTikSayisi &+= 1; return 1 }, nil, nil)
        defer { g_source_remove(kaynak) }
        yapistirGonder(editor.metinGorunumu)
        let geldi = bekle(saniye: 30) { self.belgeIcerir(editor, "Bölüm 1199") }
        let tiklar = anaDonguTikSayisi
        XCTAssertTrue(geldi, "Büyük HTML eklenemedi; belge başı: \(editor.belge.string.prefix(300))")
        XCTAssertGreaterThanOrEqual(tiklar, 5, "Ana döngü çeviri sürerken durdu (tik \(tiklar))")
        let metin = editor.belge.string
        XCTAssertTrue(metin.hasPrefix("Baş<<SON>>") || metin.hasPrefix("Baş"), "Ön ek bozuldu: \(metin.prefix(100))")
        if let ilk = metin.range(of: "Bölüm 0"), let sonIsaret = metin.range(of: "SON>>") {
            XCTAssertLessThan(ilk.lowerBound, sonIsaret.lowerBound, "Yapıştırma imleç yerine eklendi")
        } else {
            XCTFail("Bölüm işaretleri bulunamadı")
        }
        XCTAssertTrue(editor.simdiKaydet(), "Kayıt başarısız")
        let dosyada = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(dosyada.contains("Bölüm 1199"), "Kaydedilen dosyada yapıştırma yok")
        XCTAssertTrue(dosyada.contains("işaretbuyuk"))
    }

    func testHTMLCeviriOraniKareselDegil() {
        let kucuk = buyukHTML(100, isaret: "oran")
        let buyuk = buyukHTML(1600, isaret: "oran")
        func enKisa(_ html: String, _ tekrar: Int) -> Double {
            (0..<tekrar).map { _ in
                let bas = ProcessInfo.processInfo.systemUptime
                _ = LinuxPanoHTML.cevir(html, kaynak: false)
                return ProcessInfo.processInfo.systemUptime - bas
            }.min() ?? 0
        }
        let t1 = enKisa(kucuk, 4)
        let t16 = enKisa(buyuk, 2)
        print("HTML oran: \(t16 / t1) (\(t1) sn, \(t16) sn)")
        XCTAssertLessThanOrEqual(t16, 28 * t1, "16 kat veri \(t16) sn, 1 kat \(t1) sn")
    }

    /// Büyük HTML'i yapıştırır; çeviri bitip sonuç ana iş parçacığına gönderilirken tutar, `arada`yı
    /// çalıştırır, sonra bırakır. Böylece değişiklik kesin olarak çeviri başladıktan sonra olur.
    private func ceviriSurerken(_ editor: LinuxEditor, isaret: String, _ arada: () throws -> Void) throws {
        let tutucu = ArkaPlanTutucu()
        tutucu.kur()
        defer { tutucu.birak() }
        try panoyaHTMLYaz(editor, buyukHTML(200, isaret: isaret))
        yapistirGonder(editor.metinGorunumu)
        XCTAssertTrue(bekle { tutucu.sayi == 1 }, "Çeviri arka planda yapılmadı")
        try arada()
        XCTAssertEqual(tutucu.sayi, 1)
        tutucu.birak()
        pompala(300)
        bosalt()
    }

    func testHTMLCeviriSurerkenDegisiklikYoksaSonucUygulanir() throws {
        let (_, editor, _, temizle) = try kurulum("Başlangıç\n")
        defer { temizle() }
        imleciKoy(editor, editor.belge.length)
        try ceviriSurerken(editor, isaret: "denetimisaret") {
            XCTAssertFalse(belgeIcerir(editor, "denetimisaret"))
        }
        XCTAssertTrue(belgeIcerir(editor, "denetimisaret"))
    }

    func testHTMLYazarkenEskiSonucUygulanmaz() throws {
        let (_, editor, _, temizle) = try kurulum("Başlangıç\n")
        defer { temizle() }
        let konum = 3
        imleciKoy(editor, konum)
        try ceviriSurerken(editor, isaret: "yapistirildiisaret") {
            // İmleç eski yerine döner: seçim aynıdır, farkı yalnız değişiklik sayaçları görür.
            gtk_text_buffer_insert_interactive_at_cursor(editor.tampon, "Y", -1, 1)
            imleciKoy(editor, konum)
            XCTAssertEqual(LinuxMetinDonusumu.secim(editor.tampon), NSRange(location: konum, length: 0))
        }
        XCTAssertEqual(editor.belge.string, "BaşYlangıç\n")
    }

    func testHTMLSecimDegisinceEskiSonucUygulanmaz() throws {
        let (_, editor, _, temizle) = try kurulum("Başlangıç metni\n")
        defer { temizle() }
        imleciKoy(editor, editor.belge.length)
        try ceviriSurerken(editor, isaret: "secimdegistisaret") {
            LinuxMetinDonusumu.secimiAyarla(editor.tampon, NSRange(location: 0, length: 3))
        }
        XCTAssertEqual(editor.belge.string, "Başlangıç metni\n")
    }

    func testHTMLBaskaNotAcilincaEskiSonucUygulanmaz() throws {
        let (_, editor, _, temizle) = try kurulum("Birinci not\n")
        defer { temizle() }
        let klasor2 = notlarKlasoru().appendingPathComponent("Performans2-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: klasor2, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: klasor2) }
        let url2 = klasor2.appendingPathComponent("index.md")
        try "İkinci not gövdesi\n".write(to: url2, atomically: true, encoding: .utf8)
        imleciKoy(editor, 0)
        try ceviriSurerken(editor, isaret: "baskanotisaret") {
            var acildi = false
            editor.notuAc(url2) { acildi = $0 }
            XCTAssertTrue(bekle(saniye: 20) { acildi && editor.acikURL == url2 }, "İkinci not açılamadı")
            imleciKoy(editor, 0)
        }
        XCTAssertEqual(editor.belge.string, "İkinci not gövdesi\n")
        XCTAssertEqual(try String(contentsOf: url2, encoding: .utf8), "İkinci not gövdesi\n")
    }

    func testKucukHTMLArdaArdaYapistirmaKalinir() throws {
        let (_, editor, _, temizle) = try kurulum("AA##BB\n")
        defer { temizle() }
        imleciKoy(editor, try konumBul(editor, "##"))
        try panoyaHTMLYaz(editor, "<p>bir <b>xyzbir</b></p>")
        yapistirGonder(editor.metinGorunumu)
        XCTAssertTrue(bekle(saniye: 10) { self.belgeIcerir(editor, "xyzbir") }, "İlk küçük yapıştırma gelmedi")
        let son = try konumBul(editor, "xyzbir") + ("xyzbir" as NSString).length
        imleciKoy(editor, son)
        try panoyaHTMLYaz(editor, "<p>xyziki</p>")
        yapistirGonder(editor.metinGorunumu)
        XCTAssertTrue(bekle(saniye: 10) { self.belgeIcerir(editor, "xyziki") }, "İkinci küçük yapıştırma gelmedi")
        let metin = editor.belge.string
        let i1 = try XCTUnwrap(metin.range(of: "xyzbir"))
        let i2 = try XCTUnwrap(metin.range(of: "xyziki"))
        XCTAssertLessThan(i1.lowerBound, i2.lowerBound)
        XCTAssertTrue(metin.contains("AA"))
        XCTAssertTrue(metin.contains("BB"))
    }

    func testBuyukDuzMetinYapistirmaHalaCalisir() throws {
        let (_, editor, _, temizle) = try kurulum("Baş\n")
        defer { temizle() }
        imleciKoy(editor, editor.belge.length)
        let metin = (0..<1500).map { "satir \($0) ğüşiöç düz metin devam" }.joined(separator: "\n")
        try panoyaDuzYaz(editor, metin)
        yapistirGonder(editor.metinGorunumu)
        XCTAssertTrue(bekle(saniye: 20) { self.belgeIcerir(editor, "satir 1499") }, "Büyük düz metin gelmedi")
        XCTAssertTrue(belgeIcerir(editor, "satir 0 ğüşiöç"),
                      "İlk satır yok; belge başı: \(editor.belge.string.prefix(200).debugDescription)")
    }

    // MARK: 3) Geçmiş önizlemesi

    private func surumYaz(_ url: URL, _ dosyaAdi: String, _ icerik: String) throws {
        let dizin = SayfaGecmisi.klasor(url)
        try FileManager.default.createDirectory(at: dizin, withIntermediateDirectories: true)
        try icerik.write(to: dizin.appendingPathComponent(dosyaAdi), atomically: true, encoding: .utf8)
    }

    private func gecmisAc(_ pencere: LinuxPencere, _ editor: LinuxEditor, _ url: URL) -> LinuxGecmisPenceresi {
        let g = LinuxGecmisPenceresi(anaPencere: pencere, editor: editor, url: url)
        g.goster()
        return g
    }

    private func onizlemeMetni(_ g: LinuxGecmisPenceresi) -> String { g.adaptor.belge.string }

    private func yukleDugmesiAcik(_ g: LinuxGecmisPenceresi) -> Bool {
        gtk_widget_get_sensitive(g.yukle) != 0
    }

    func testGecmisHizliSecimdeYalnizSonSurumYuklenir() throws {
        let (pencere, editor, url, temizle) = try kurulum("Güncel not gövdesi\n")
        defer { temizle() }
        try surumYaz(url, "2026-01-01_10-00-00.md", "ESKIbir sürüm gövdesi.\n")
        try surumYaz(url, "2026-01-02_10-00-00.md", "ORTAiki sürüm gövdesi.\n")
        try surumYaz(url, "2026-01-03_10-00-00.md", "YENIuc sürüm gövdesi.\n")
        let g = gecmisAc(pencere, editor, url)
        defer { g.kapat() }
        XCTAssertTrue(bekle(saniye: 20) { self.onizlemeMetni(g).contains("YENIuc") && self.yukleDugmesiAcik(g) },
                      "İlk sürüm önizlemesi gelmedi: \(onizlemeMetni(g).prefix(100))")
        // Hızlı ardışık seçim: ara sürümün zamanlayıcısı hiç dolmadan iptal edilir.
        let liste = OpaquePointer(g.liste)
        gtk_list_box_select_row(liste, gtk_list_box_get_row_at_index(liste, 1))
        gtk_list_box_select_row(liste, gtk_list_box_get_row_at_index(liste, 2))
        XCTAssertFalse(yukleDugmesiAcik(g), "Seçim değişince geri yükleme düğmesi kapanmalı")
        XCTAssertEqual(onizlemeMetni(g), "Önizleme hazırlanıyor…")
        var araGorundu = false
        let son = simdiMs() + 20_000
        var bitti = false
        while simdiMs() < son {
            if onizlemeMetni(g).contains("ORTAiki") { araGorundu = true }
            if onizlemeMetni(g).contains("ESKIbir") && yukleDugmesiAcik(g) { bitti = true; break }
            if GrafikTestOrtami.glibTuru() == 0 { usleep(500) }
        }
        XCTAssertTrue(bitti, "Son seçim yüklenemedi: \(onizlemeMetni(g).prefix(100))")
        XCTAssertFalse(araGorundu, "Ara sürüm hiç yüklenmemeliydi")
        XCTAssertFalse(onizlemeMetni(g).contains("ORTAiki") || onizlemeMetni(g).contains("YENIuc"))
        XCTAssertTrue(onizlemeMetni(g).contains("ESKIbir"))
    }

    func testGecmisBuyukSurumDilimliEtiketlemeAyni() throws {
        let (pencere, editor, url, temizle) = try kurulum("Güncel not\n")
        defer { temizle() }
        var md = "Büyük sürüm başlığı öncesi paragraf.\n\n```swift\n"
        md += (0..<1500).map { "let deger\($0) = islev(\($0)) // bölüm" }.joined(separator: "\n")
        md += "\n```\n\n> [!💡 mavi] büyük uyarı bir\n> büyük uyarı iki\n\nKuyruk paragrafı SONISARET.\n"
        try surumYaz(url, "2026-02-01_10-00-00.md", md)
        let g = gecmisAc(pencere, editor, url)
        defer { g.kapat() }
        XCTAssertTrue(bekle(saniye: 30) { self.onizlemeMetni(g).contains("SONISARET") && self.yukleDugmesiAcik(g) },
                      "Büyük önizleme bitmedi (uzunluk \(g.adaptor.belge.length))")
        XCTAssertGreaterThan(g.adaptor.belge.length, 40_000)
        if let fark = etiketUyusmazligi(tampon: g.tampon, belge: g.adaptor.belge) {
            XCTFail("dilimli etiketleme: \(fark)")
        }
    }

    func testGecmisPencereKapanincaGecSonucCokertmez() throws {
        let (pencere, editor, url, temizle) = try kurulum("Güncel not\n")
        defer { temizle() }
        try surumYaz(url, "2026-01-01_10-00-00.md", "eski sürüm\n")
        // Arka plan işi sonucu gönderirken durdurulur; pencere tam o sırada kapanır.
        let tutucu = ArkaPlanTutucu(atla: 1, beklet: true) // ilk gönderim sürüm listesidir
        tutucu.kur()
        defer { tutucu.birak() }
        weak var zayif: LinuxGecmisPenceresi?
        do {
            let g = gecmisAc(pencere, editor, url)
            zayif = g
            XCTAssertTrue(bekle { tutucu.sayi == 1 }, "Önizleme arka planda hazırlanmadı")
            XCTAssertEqual(g.surumler.count, 1)
            g.kapat()
            XCTAssertTrue(g.kapatildi)
        }
        pompala(300)
        XCTAssertNil(zayif, "Arka plan işi pencereyi tutuyor; GTK nesneleri ana iş parçacığı dışında bırakılabilir")
        tutucu.birak()
        pompala(300)
        bosalt()
    }

    func testGecmisSecimDegisinceHazirSonucAtilir() throws {
        let (pencere, editor, url, temizle) = try kurulum("Güncel not\n")
        defer { temizle() }
        try surumYaz(url, "2026-01-01_10-00-00.md", "ESKIbir\n")
        try surumYaz(url, "2026-01-02_10-00-00.md", "YENIiki\n")
        let tutucu = ArkaPlanTutucu(atla: 1)
        tutucu.kur()
        defer { tutucu.birak() }
        let g = gecmisAc(pencere, editor, url)
        defer { g.kapat() }
        XCTAssertTrue(bekle { tutucu.sayi == 1 }, "Önizleme arka planda hazırlanmadı")
        XCTAssertEqual(g.surumler.count, 2)
        let liste = OpaquePointer(g.liste)
        gtk_list_box_select_row(liste, gtk_list_box_get_row_at_index(liste, 1))
        tutucu.birak()
        bosalt()
        XCTAssertEqual(onizlemeMetni(g), "Önizleme hazırlanıyor…")
        XCTAssertFalse(yukleDugmesiAcik(g))
        // Önceki sürümün geri yüklemesi bu sırada başarısız olursa düğme erken açılmaz.
        g.geriYuklemeBasarisiz(CocoaError(.fileReadUnknown))
        XCTAssertFalse(yukleDugmesiAcik(g))
        XCTAssertTrue(bekle { self.onizlemeMetni(g).contains("ESKIbir") && self.yukleDugmesiAcik(g) })
    }

    func testGecmisOkunamayanSurumHataGosterir() throws {
        let (pencere, editor, url, temizle) = try kurulum("Güncel not\n")
        defer { temizle() }
        // Geçerli zaman damgalı ama UTF-8 çözülemeyen sürüm dosyası okuma hatası üretir.
        let dizin = SayfaGecmisi.klasor(url)
        try FileManager.default.createDirectory(at: dizin, withIntermediateDirectories: true)
        try Data([0xFF, 0x30, 0xFF]).write(to: dizin.appendingPathComponent("2026-03-01_10-00-00.md"))
        let g = gecmisAc(pencere, editor, url)
        defer { g.kapat() }
        XCTAssertTrue(bekle(saniye: 20) { self.onizlemeMetni(g) == "Sürüm okunamadı." },
                      "Hata metni görünmedi: \(onizlemeMetni(g).prefix(100))")
        XCTAssertFalse(yukleDugmesiAcik(g))
    }
}
