import CGtk
import Foundation
import NotDefteriCekirdek

private final class TabloTusHedefi {
    weak var hedef: LinuxTabloHucreEditoru?
    init(_ hedef: LinuxTabloHucreEditoru) { self.hedef = hedef }
}
private let tabloTusC: @convention(c) (gpointer?, guint, guint, GdkModifierType, gpointer?) -> gboolean = {
    _, tus, _, durum, veri in
    guard let veri else { return 0 }
    return Unmanaged<TabloTusHedefi>.fromOpaque(veri).takeUnretainedValue().hedef?.tusIsle(tus, durum: durum.rawValue) == true ? 1 : 0
}

/// Native editing owns selection, preedit and clipboard; every completed edit is mirrored immediately.
final class LinuxTabloHucreEditoru {
    let widget = gtk_entry_new()!
    var gezin: ((Int) -> Void)?
    var sonrakiSatir: (() -> Void)?
    var kapat: (() -> Void)?
    var geriAl: ((Bool) -> Void)?
    private var ayarlaniyor = false
    private let degisti: (String) -> Void

    init(metin: String, degisti: @escaping (String) -> Void) {
        self.degisti = degisti
        g_object_ref_sink(UnsafeMutableRawPointer(widget))
        metniAyarla(metin)
        gtk_widget_add_css_class(widget, "nd-tablo-hucresi")
        let stil = gtk_css_provider_new()!
        gtk_css_provider_load_from_data(stil, "entry.nd-tablo-hucresi { min-height: 0; min-width: 0; padding: 0 2px; font-family: monospace; font-size: \(Int(kTabanPunto))px; } entry.nd-tablo-hucresi text { min-height: 0; padding: 0; }", -1)
        gtk_style_context_add_provider(gtk_widget_get_style_context(widget), nd_style_provider(stil), guint(GTK_STYLE_PROVIDER_PRIORITY_APPLICATION))
        g_object_unref(UnsafeMutableRawPointer(stil))
        GtkKoprusu.sinyalBagla(UnsafeMutableRawPointer(widget), "notify::text") { [weak self] (_: gpointer?) in
            guard let self, !self.ayarlaniyor else { return }
            self.degisti(String(cString: gtk_editable_get_text(OpaquePointer(self.widget))))
        }
        let tuslar = gtk_event_controller_key_new()!
        gtk_event_controller_set_propagation_phase(tuslar, GTK_PHASE_CAPTURE)
        let veri = Unmanaged.passRetained(TabloTusHedefi(self)).toOpaque()
        g_signal_connect_data(UnsafeMutableRawPointer(tuslar), "key-pressed", unsafeBitCast(tabloTusC, to: GCallback.self), veri,
                              { veri, _ in if let veri { Unmanaged<TabloTusHedefi>.fromOpaque(veri).release() } }, GConnectFlags(rawValue: 0))
        gtk_widget_add_controller(widget, tuslar)
    }
    deinit { g_object_unref(UnsafeMutableRawPointer(widget)) }
    func metniAyarla(_ metin: String) {
        ayarlaniyor = true
        gtk_editable_set_text(OpaquePointer(widget), metin)
        ayarlaniyor = false
    }
    func tusIsle(_ tus: UInt32, durum: UInt32) -> Bool {
        let shift = durum & GDK_SHIFT_MASK.rawValue != 0
        if durum & GDK_CONTROL_MASK.rawValue != 0 {
            if [0x7a, 0x5a, 0x79, 0x59].contains(tus) { geriAl?(shift || tus == 0x79 || tus == 0x59); return true }
            return false
        }
        switch tus {
        case 0xff09: gezin?(shift ? -1 : 1); return true
        case 0xfe20: gezin?(-1); return true
        case 0xff0d, 0xff8d: sonrakiSatir?(); return true
        case 0xff1b: kapat?(); return true
        default: return false
        }
    }
}

/// Belgede bulunan bir tablonun kaydı: görsel aralığı, kimliği ve hücre modeli.
struct LinuxTabloKaydi {
    let aralik: NSRange
    let kimlik: String
    var model: TabloModeli
}

enum LinuxTablolar {
    static func kur(editor: LinuxEditor) {
        let yonetici = LinuxTabloYoneticisi(editor: editor)
        yonetici.kur()
    }

    /// Tabloların kimlik → sarma sınırı haritası (`0` sınırsız demektir). Geçmiş adımları,
    /// konumların hangi genişlikte kaydedildiğini taşır; geri alma o genişliği sessizce
    /// geri yükleyip adımı uyguladıktan sonra güncel sınıra yeniden sarar.
    static func sinirHaritasi(_ metin: NSAttributedString) -> [String: Int] {
        guard (metin.string as NSString).contains("┌") else { return [:] }
        var sonuc: [String: Int] = [:]
        metin.enumerateAttribute(kTabloGorselAnahtari, in: NSRange(location: 0, length: metin.length)) { deger, alt, _ in
            guard let id = deger as? String,
                  let model = TabloModeli(oznitelik: metin.attribute(kTabloModeliAnahtari, at: alt.location, effectiveRange: nil)) else { return }
            sonuc[id] = model.enCokKarakterSutunu ?? 0
        }
        return sonuc
    }

    /// Belgede görseli modeliyle birebir eşleşen tablolar, soldan sağa.
    static func kayitlar(editor: LinuxEditor) -> [LinuxTabloKaydi] {
        editor.belgeyiOku { belge in
            var sonuc: [LinuxTabloKaydi] = []
            belge.enumerateAttribute(kTabloGorselAnahtari, in: NSRange(location: 0, length: belge.length)) { deger, alt, _ in
                guard let id = deger as? String,
                      let model = TabloModeli(oznitelik: belge.attribute(kTabloModeliAnahtari, at: alt.location, effectiveRange: nil)),
                      (belge.string as NSString).substring(with: alt) == model.gorsel().metin else { return }
                sonuc.append(LinuxTabloKaydi(aralik: alt, kimlik: id, model: model))
            }
            return sonuc
        }
    }

    /// Metin görünümünün monospace karakter genişliği; Pango ile ölçülür, tahmin yapılmaz.
    static func karakterGenisligi(editor: LinuxEditor) -> Double? {
        let widget: UnsafeMutablePointer<GtkWidget> = GtkKoprusu.gtkIsaretci(UnsafeMutableRawPointer(editor.metinGorunumu))
        guard let yerlesim = gtk_widget_create_pango_layout(widget, String(repeating: "M", count: 100)) else { return nil }
        defer { g_object_unref(UnsafeMutableRawPointer(yerlesim)) }
        // Yeni yerleşimde pango_layout_get_font_description NULL döner; açıklama widget
        // bağlamından alınır ve aynı boyutta monospace ailesine çevrilir.
        if let aciklama = pango_context_get_font_description(gtk_widget_get_pango_context(widget)) {
            let kopya = pango_font_description_copy(aciklama)!
            pango_font_description_set_family(kopya, "monospace")
            pango_layout_set_font_description(yerlesim, kopya)
            pango_font_description_free(kopya)
        }
        var en: Int32 = 0, boy: Int32 = 0
        pango_layout_get_pixel_size(yerlesim, &en, &boy)
        guard en > 0 else { return nil }
        return Double(en) / 100
    }

    /// Görünür genişliğin tabloya kalan kısmının karakter karşılığı. Sınır yoksa (`nil`)
    /// yerleşim henüz oluşmamıştır; o durumda hiçbir şey sarılmaz.
    static func enCokKarakterSutunu(editor: LinuxEditor) -> Int? {
        let gorunum: UnsafeMutablePointer<GtkTextView> = GtkKoprusu.gtkIsaretci(UnsafeMutableRawPointer(editor.metinGorunumu))
        guard gtk_widget_get_width(editor.metinGorunumu) > 0,
              let yatay = gtk_scrollable_get_hadjustment(OpaquePointer(editor.metinGorunumu)) else { return nil }
        let gorunur = gtk_adjustment_get_page_size(yatay)
        guard gorunur > 0, let karakter = karakterGenisligi(editor: editor), karakter > 0 else { return nil }
        // Tablo etiketi 14 birim sol girinti taşır (LinuxBelgeAdaptoru); sayfa kenarı sol
        // kenar boşluğundadır ve iki kez sayılmaz.
        let kullanilabilir = Double(gorunur) - Double(gtk_text_view_get_left_margin(gorunum))
            - Double(gtk_text_view_get_right_margin(gorunum)) - 14
        guard kullanilabilir > 0 else { return nil }
        let sinir = Int((kullanilabilir / karakter).rounded(.down))
        return sinir > 0 ? sinir : nil
    }

    /// Seçimin/kaydırma çapasının tek tabloda yeniden sarma sonrası karşılığı. Konum, görsel
    /// parçadan görünen metne, oradan yeni görseldeki aynı parçaya eşlenir.
    static func harita(_ secim: NSRange, aralik: NSRange, model: TabloModeli, yeniModel: TabloModeli) -> NSRange {
        func tek(_ konum: Int) -> Int {
            if konum <= aralik.location { return konum }
            let yeniUzunluk = (yeniModel.gorsel().metin as NSString).length
            if konum >= NSMaxRange(aralik) { return konum + yeniUzunluk - aralik.length }
            let yer = konum - aralik.location
            let eskiGorsel = model.gorsel()
            let yeniGorsel = yeniModel.gorsel()
            for r in eskiGorsel.hucreParcalari.indices {
                for c in eskiGorsel.hucreParcalari[r].indices {
                    for parca in eskiGorsel.hucreParcalari[r][c] {
                        let bas = parca.gorselAralik.location, son = NSMaxRange(parca.gorselAralik)
                        guard yer >= bas, yer <= son else { continue }
                        let gorunen = parca.kaynakAralik.location + min(yer - bas, parca.gorselAralik.length)
                        if r < yeniGorsel.hucreParcalari.count, c < yeniGorsel.hucreParcalari[r].count {
                            for yeniParca in yeniGorsel.hucreParcalari[r][c] {
                                let ybas = yeniParca.kaynakAralik.location
                                if gorunen >= ybas, gorunen <= NSMaxRange(yeniParca.kaynakAralik) {
                                    return aralik.location + yeniParca.gorselAralik.location + (gorunen - ybas)
                                }
                            }
                            if let sonParca = yeniGorsel.hucreParcalari[r][c].last {
                                return aralik.location + NSMaxRange(sonParca.gorselAralik)
                            }
                        }
                        return aralik.location + min(yer, yeniUzunluk)
                    }
                }
            }
            return aralik.location + min(yer, yeniUzunluk)
        }
        let bas = tek(secim.location), son = tek(NSMaxRange(secim))
        return NSRange(location: bas, length: max(0, son - bas))
    }

    /// Dönüşümün ürettiği modelle tabloları sağdan sola sessizce yeniden çizer; seçim
    /// mantıksal konumda korunur. Değişen (kayıt, yeni model) çiftleri döner.
    @discardableResult
    static func sessizSinirla(editor: LinuxEditor, donusum: (LinuxTabloKaydi) -> TabloModeli?) -> [(LinuxTabloKaydi, TabloModeli)] {
        guard editor.editorEtkin else { return [] }
        let belgeMetni = editor.belgeyiOku { $0.string }
        guard belgeMetni.contains("┌") else { return [] }
        var secimSimdi = LinuxMetinDonusumu.secim(editor.tampon)
        var uygulananlar: [(LinuxTabloKaydi, TabloModeli)] = []
        // Sağdan sola: değiştirilen tablonun solundaki aralıklar ve seçim konumları kaymaz.
        for kayit in kayitlar(editor: editor).reversed() {
            guard let yeniModel = donusum(kayit),
                  yeniModel.gorsel().metin != (belgeMetni as NSString).substring(with: kayit.aralik) else { continue }
            let haritali = harita(secimSimdi, aralik: kayit.aralik, model: kayit.model, yeniModel: yeniModel)
            editor.gorunumuSessizDegistir(kayit.aralik, ile: tabloModeliGorseliUret(yeniModel, kimlik: kayit.kimlik),
                                          secim: haritali)
            secimSimdi = haritali
            uygulananlar.append((kayit, yeniModel))
        }
        return uygulananlar
    }

    /// Geçmiş adımının kaydedildiği genişlikleri sessizce geri yükler: adım mutlak
    /// konumlarıyla yeniden geçerli olur; uygulamadan sonra `guncelSiniriUygula` sarar.
    static func sinirlariGeriYukle(editor: LinuxEditor, harita: [String: Int]) {
        guard !harita.isEmpty else { return }
        sessizSinirla(editor: editor) { kayit in
            guard let hedef = harita[kayit.kimlik] else { return nil }
            let sinir = hedef > 0 ? hedef : nil
            return kayit.model.enCokKarakterSutunu == sinir ? nil : kayit.model.sinirlayarak(sinir)
        }
    }

    /// Tüm tabloları güncel pencere sınırına sessizce yeniden sarar.
    static func guncelSiniriUygula(editor: LinuxEditor) {
        guard let sinir = enCokKarakterSutunu(editor: editor) else { return }
        sessizSinirla(editor: editor) { kayit in
            kayit.model.enCokKarakterSutunu == sinir ? nil : kayit.model.sinirlayarak(sinir)
        }
    }
}

private final class LinuxTabloYoneticisi {
    private weak var editor: LinuxEditor?
    private var giris: LinuxTabloHucreEditoru?
    /// TextView overlay çocukları bu GTK sürümünde sökülüp yeniden eklenince
    /// bayat çizim kaydı bırakabiliyor. Tek giriş alanı yeniden konumlandırılır.
    private var girisOnbellek: LinuxTabloHucreEditoru?
    private var kimlik: String?
    private var satir = 0
    private var sutun = 0
    /// Açık hücrenin görsel parça sırası; sarılmış hücrede giriş bu parçanın üstüne konur.
    private var parcaIndeksi = 0
    private var uygulaniyor = false
    /// Yeniden sarma sürerken boyut kancası yinelenmesin (kendi tetiklediği sinyal döngüsü).
    private var sariliyor = false
    private var kendiBelgesi: String?
    private var etkilesim: UInt = 0
    private var gorunum: UnsafeMutablePointer<GtkTextView>? {
        editor.map { UnsafeMutableRawPointer($0.metinGorunumu).assumingMemoryBound(to: GtkTextView.self) }
    }
    init(editor: LinuxEditor) { self.editor = editor }
    func kur() {
        guard let editor else { return }
        // The editor retains the manager through these callbacks; manager references editor weakly.
        editor.tiklamaOncesi.append { [self] x, y in tiklandi(x, y) }
        editor.metinEklemeOncesi.append { [self] konum, metin in ekle(konum, metin) }
        editor.metinSilmeOncesi.append { [self] aralik in sil(aralik) }
        editor.degisiklikSonrasi.append { [self] in
            if !uygulaniyor { siniriUygula(); yenile() }
        }
        editor.boyutDegisti.append { [self] in
            if !sariliyor { siniriUygula() }
            konumlandir()
        }
        editor.notKapanmadanOnce.append { [self] in kapat() }
        editor.notAcildi.append { [self] _, _ in
            kapat()
            // Açılışta yerleşim henüz yapılmadıysa sınır o an ölçülemez; boyut kancası da uygular.
            Platform.anaIsParcaciginda { [self] in siniriUygula() }
        }
    }
    private func tablolar() -> [LinuxTabloKaydi] {
        guard let editor else { return [] }
        return LinuxTablolar.kayitlar(editor: editor)
    }
    private func etkin() -> LinuxTabloKaydi? { tablolar().first { $0.kimlik == kimlik } }
    // Hücre/parça eşlemesi modelden gelir: literal │ içerik olabilir, ayıraç değildir.
    private func hucre(_ tablo: LinuxTabloKaydi, konum: Int) -> (satir: Int, sutun: Int, parcaIndeksi: Int, gorunenKonumu: Int)? {
        tablo.model.hucreKonumu(gorselKonumu: konum - tablo.aralik.location)
    }
    private func tiklandi(_ x: Double, _ y: Double) -> Bool {
        guard let editor, let gorunum, editor.editorEtkin else { return false }
        var bx: Int32 = 0, by: Int32 = 0, iter = GtkTextIter()
        gtk_text_view_window_to_buffer_coords(gorunum, GTK_TEXT_WINDOW_WIDGET, Int32(x), Int32(y), &bx, &by)
        gtk_text_view_get_iter_at_location(gorunum, &iter, bx, by)
        let konum = LinuxMetinDonusumu.konum(iter)
        guard let tablo = tablolar().first(where: { NSLocationInRange(konum, $0.aralik) }) else { kapat(); return false }
        guard let bilgi = hucre(tablo, konum: konum) else { kapat(); return true }
        // TextView capture aşamasında olduğundan açık yerel girişe tıklama önce
        // buraya ulaşır. Aynı hücrede yeniden kurmak imleci sona taşır ve eski
        // overlay çocuğunu ebeveyninden koparır; olayı GtkEntry'ye bırak.
        guard giris == nil || tablo.kimlik != kimlik || bilgi.satir != satir || bilgi.sutun != sutun else { return false }
        ac(tablo, satir: bilgi.satir, sutun: bilgi.sutun, parcaIndeksi: bilgi.parcaIndeksi, tumunuSec: false)
        return true
    }
    private func ac(_ tablo: LinuxTabloKaydi, satir: Int, sutun: Int, parcaIndeksi: Int = 0, tumunuSec: Bool) {
        guard let gorunum else { return }
        kapat()
        self.kimlik = tablo.kimlik; self.satir = satir; self.sutun = sutun; self.parcaIndeksi = parcaIndeksi
        let metin = tablo.model.hucre(satir: satir, sutun: sutun) ?? ""
        let giris: LinuxTabloHucreEditoru
        if let onbellek = girisOnbellek {
            giris = onbellek
            giris.metniAyarla(metin)
        } else {
            giris = LinuxTabloHucreEditoru(metin: metin) { [weak self] in self?.kaydet($0) }
            giris.gezin = { [weak self] in self?.gezin($0) }
            giris.sonrakiSatir = { [weak self] in
                guard let self, let tablo = self.etkin() else { return }
                let r = self.satir + 1
                if r < tablo.model.satirSayisi { self.ac(tablo, satir: r, sutun: self.sutun, tumunuSec: true) } else { self.kapat() }
            }
            giris.kapat = { [weak self] in self?.kapat(odakla: true) }
            giris.geriAl = { [weak self] ileri in
                guard let self else { return }
                let konum = self.giris.map { gtk_editable_get_position(OpaquePointer($0.widget)) } ?? 0
                self.editor?.geriAlIstendi(ileri: ileri)
                self.yenile()
                if let giris = self.giris {
                    gtk_widget_grab_focus(giris.widget)
                    gtk_editable_set_position(OpaquePointer(giris.widget), konum)
                }
            }
            girisOnbellek = giris
            gtk_text_view_add_overlay(gorunum, giris.widget, 0, 0)
        }
        self.giris = giris
        gtk_widget_set_visible(giris.widget, 1)
        konumlandir()
        gtk_widget_grab_focus(giris.widget)
        if tumunuSec { gtk_editable_select_region(OpaquePointer(giris.widget), 0, -1) }
        else { gtk_editable_set_position(OpaquePointer(giris.widget), -1) }
    }
    private func kaydet(_ metin: String, hedef: LinuxTabloKaydi? = nil, hedefSatir: Int? = nil, hedefSutun: Int? = nil) {
        let satir = hedefSatir ?? self.satir, sutun = hedefSutun ?? self.sutun
        guard let editor, var tablo = hedef ?? etkin(), !uygulaniyor else { return }
        let oncekiMarkdown = tablo.model.markdown()
        guard tablo.model.hucreyiGuncelle(satir: satir, sutun: sutun, metin: metin) else { return }
        if tablo.model.markdown() == oncekiMarkdown {
            kendiBelgesi = editor.belge.string
            return
        }
        // Görsel, modelin taşıdığı sınırla kurulur; sınırsız tam yeniden ayrıştırma sarımı bozar.
        if let sinir = enCokKarakterSutunu() { tablo.model = tablo.model.sinirlayarak(sinir) }
        let yeni = tabloModeliGorseliUret(tablo.model, kimlik: tablo.kimlik)
        let alt = tablo.model.hucreAraligi(satir: satir, sutun: sutun) ?? NSRange(location: 0, length: 0)
        uygulaniyor = true
        editor.aralikDegistir(tablo.aralik, ile: yeni, secim: NSRange(location: tablo.aralik.location + alt.location, length: 0))
        kendiBelgesi = editor.belge.string
        uygulaniyor = false
        konumlandir()
    }
    private func gezin(_ yon: Int) {
        guard let tablo = etkin() else { kapat(); return }
        let indeks = satir * tablo.model.sutunSayisi + sutun + yon
        guard indeks >= 0, indeks < tablo.model.satirSayisi * tablo.model.sutunSayisi else { kapat(odakla: true); return }
        ac(tablo, satir: indeks / tablo.model.sutunSayisi, sutun: indeks % tablo.model.sutunSayisi, tumunuSec: true)
    }
    private func konumlandir() {
        guard let editor, let gorunum, let giris, let tablo = etkin(),
              let parcalar = tablo.model.hucreParcalari(satir: satir, sutun: sutun), !parcalar.isEmpty else { return }
        // Giriş, tıklanan (ya da gezinilen) görsel parçanın üstüne konur; genişlik o görsel
        // satırdaki sütun bölümüdür, hücre metninin tamamı değildir.
        let parca = parcalar[min(parcaIndeksi, parcalar.count - 1)]
        var bas = LinuxMetinDonusumu.iter(editor.tampon, tablo.aralik.location + parca.gorselAralik.location)
        let gorsel = tablo.model.gorsel()
        let ns = gorsel.metin as NSString
        let satirAraligi = ns.lineRange(for: NSRange(location: parca.gorselAralik.location, length: 0))
        var sag = NSMaxRange(satirAraligi) - 2
        for r in gorsel.hucreParcalari.indices {
            for c in gorsel.hucreParcalari[r].indices {
                for p in gorsel.hucreParcalari[r][c] {
                    let baslangic = p.gorselAralik.location
                    if baslangic > parca.gorselAralik.location, NSLocationInRange(baslangic, satirAraligi) {
                        sag = min(sag, baslangic - 2)
                    }
                }
            }
        }
        var son = LinuxMetinDonusumu.iter(editor.tampon, tablo.aralik.location + sag)
        var a = GdkRectangle(), b = GdkRectangle()
        gtk_text_view_get_iter_location(gorunum, &bas, &a)
        gtk_text_view_get_iter_location(gorunum, &son, &b)
        gtk_widget_set_size_request(giris.widget, max(60, b.x - a.x + 8), max(18, a.height))
        gtk_text_view_move_overlay(gorunum, giris.widget, a.x - 2, a.y)
    }
    private func yenile() {
        guard let giris else { return }
        if editor?.belge.string == kendiBelgesi { konumlandir(); return }
        guard let tablo = etkin(), let metin = tablo.model.hucre(satir: satir, sutun: sutun) else { kapat(); return }
        if String(cString: gtk_editable_get_text(OpaquePointer(giris.widget))) != metin {
            giris.metniAyarla(metin)
        }
        konumlandir()
    }
    // MARK: Yeniden sarma (pencere genişliğine uyum)

    /// Metin görünümünün monospace karakter genişliği; Pango ile ölçülür, tahmin yapılmaz.
    private func karakterGenisligi() -> Double? {
        editor.flatMap { LinuxTablolar.karakterGenisligi(editor: $0) }
    }

    /// Görünür genişliğin tabloya kalan kısmının karakter karşılığı. Sınır yoksa (`nil`)
    /// yerleşim henüz oluşmamıştır; o durumda hiçbir şey sarılmaz.
    private func enCokKarakterSutunu() -> Int? {
        editor.flatMap { LinuxTablolar.enCokKarakterSutunu(editor: $0) }
    }

    private func iterYuksekligi(_ konum: Int) -> Int32 {
        guard let editor, let gorunum else { return 0 }
        var iter = LinuxMetinDonusumu.iter(editor.tampon, konum)
        var kare = GdkRectangle()
        gtk_text_view_get_iter_location(gorunum, &iter, &kare)
        return kare.y
    }

    /// Tüm tabloları güncel sınıra sessizce yeniden sarar: geri alma adımı eklemez, notu
    /// düzenlendi saymaz, seçim ve kaydırma konumunu korur. Sınır değişmediyse hiçbir şey yapmaz.
    private func siniriUygula() {
        guard !sariliyor, !uygulaniyor, let editor, editor.editorEtkin, let sinir = enCokKarakterSutunu() else { return }
        guard editor.belgeyiOku({ $0.string.contains("┌") }) else { return }
        let dikeyAyar = gtk_scrollable_get_vadjustment(OpaquePointer(editor.metinGorunumu))
        let yatayAyar = gtk_scrollable_get_hadjustment(OpaquePointer(editor.metinGorunumu))
        let dikeyDeger = dikeyAyar.map { gtk_adjustment_get_value($0) } ?? 0
        let yatayDeger = yatayAyar.map { gtk_adjustment_get_value($0) } ?? 0
        let baglantiKonumu = editor.okunanKonum()
        let baglantiY = iterYuksekligi(baglantiKonumu)
        sariliyor = true
        defer { sariliyor = false }
        let degisenler = LinuxTablolar.sessizSinirla(editor: editor) { kayit in
            kayit.model.enCokKarakterSutunu == sinir ? nil : kayit.model.sinirlayarak(sinir)
        }
        guard !degisenler.isEmpty else { return }
        // Kaydırma çapası aynı mantıksal konumda kalsın; yatay değer sığan genişlikte sıfırlanır.
        if let dikeyAyar {
            var baglanan = baglantiKonumu
            for (kayit, yeniModel) in degisenler {
                baglanan = LinuxTablolar.harita(NSRange(location: baglanan, length: 0), aralik: kayit.aralik,
                                                model: kayit.model, yeniModel: yeniModel).location
            }
            let fark = Double(iterYuksekligi(baglanan) - baglantiY)
            if fark != 0 { gtk_adjustment_set_value(dikeyAyar, dikeyDeger + fark) }
        }
        if let yatayAyar { gtk_adjustment_set_value(yatayAyar, yatayDeger) }
        if giris != nil { kendiBelgesi = editor.belge.string }
        konumlandir()
    }

    private func kapat(odakla: Bool = false) {
        etkilesim &+= 1
        if let giris { gtk_widget_set_visible(giris.widget, 0) }
        giris = nil; kimlik = nil; kendiBelgesi = nil
        if odakla, let editor, !editor.yokEdildi { gtk_widget_grab_focus(editor.metinGorunumu) }
    }
    private struct BekleyenHucre {
        let kimlik: String
        let satir: Int
        let sutun: Int
        let parca: Int
        var metin: String
        var eklemeYeri: Int?
        let belge: String
    }
    private var bekleyen: BekleyenHucre?
    private func planla(_ islem: BekleyenHucre) {
        let zatenPlanli = bekleyen != nil
        bekleyen = islem
        guard !zatenPlanli, let editor else { return }
        let url = editor.acikURL, nesil = editor.nesil, odakNesli = etkilesim
        Platform.anaIsParcaciginda { [weak self, weak editor] in
            guard let self else { return }
            let islem = self.bekleyen
            self.bekleyen = nil
            guard let islem, let editor, !editor.yokEdildi, editor.editorEtkin,
                  editor.acikURL == url, editor.nesil == nesil, editor.belge.string == islem.belge,
                  let tablo = self.tablolar().first(where: { $0.kimlik == islem.kimlik }) else { return }
            if self.etkilesim == odakNesli {
                self.ac(tablo, satir: islem.satir, sutun: islem.sutun, parcaIndeksi: islem.parca, tumunuSec: false)
                self.giris?.metniAyarla(islem.metin)
                self.kaydet(islem.metin)
                if let giris = self.giris { gtk_editable_set_position(OpaquePointer(giris.widget), -1) }
            } else {
                self.kaydet(islem.metin, hedef: tablo, hedefSatir: islem.satir, hedefSutun: islem.sutun)
            }
        }
    }
    private func ekle(_ konum: Int, _ metin: String) -> Bool {
        guard let editor,
              let tablo = tablolar().first(where: { NSLocationInRange(konum, $0.aralik) }) else { return false }
        // A selection replacement emits delete then insert before GTK returns to its loop.
        // Both signals contribute to one model transaction while the buffer remains untouched.
        if var islem = bekleyen, islem.kimlik == tablo.kimlik,
           islem.belge == editor.belge.string, let yer = islem.eklemeYeri {
            let ns = islem.metin as NSString
            let bas = min(yer, ns.length)
            islem.metin = ns.replacingCharacters(in: NSRange(location: bas, length: 0), with: metin)
            islem.eklemeYeri = bas + (metin as NSString).length
            planla(islem)
            return true
        }
        guard let bilgi = hucre(tablo, konum: konum), let eski = tablo.model.hucre(satir: bilgi.satir, sutun: bilgi.sutun),
              let gorunenYer = tablo.model.gorunenKonumdanHucreKonumuna(satir: bilgi.satir, sutun: bilgi.sutun,
                                                                      konum: bilgi.gorunenKonumu) else { return true }
        let ns = eski as NSString
        let yer = min(max(0, gorunenYer), ns.length)
        let yeni = ns.replacingCharacters(in: NSRange(location: yer, length: 0), with: metin)
        planla(BekleyenHucre(kimlik: tablo.kimlik, satir: bilgi.satir, sutun: bilgi.sutun, parca: bilgi.parcaIndeksi,
                            metin: yeni, eklemeYeri: yer + (metin as NSString).length, belge: editor.belge.string))
        return true
    }
    private func sil(_ aralik: NSRange) -> Bool {
        let kesisen = tablolar().filter { NSIntersectionRange($0.aralik, aralik).length > 0 }
        guard !kesisen.isEmpty else { return false }
        if kesisen.allSatisfy({ aralik.location <= $0.aralik.location && NSMaxRange(aralik) >= NSMaxRange($0.aralik) }) { kapat(); return false }
        // İki uç da aynı hücrenin parçalarına eşlenmeli; aradaki görsel satırlar (çerçeve,
        // dolgu, öteki hücrelerin boşlukları) kaynak metne dahil değildir.
        guard let editor, kesisen.count == 1, let tablo = kesisen.first,
              let basBilgi = hucre(tablo, konum: aralik.location),
              let sonBilgi = hucre(tablo, konum: NSMaxRange(aralik)),
              basBilgi.satir == sonBilgi.satir, basBilgi.sutun == sonBilgi.sutun,
              let eski = tablo.model.hucre(satir: basBilgi.satir, sutun: basBilgi.sutun),
              let basYer = tablo.model.gorunenKonumdanHucreKonumuna(satir: basBilgi.satir, sutun: basBilgi.sutun,
                                                                  konum: basBilgi.gorunenKonumu),
              let sonYer = tablo.model.gorunenKonumdanHucreKonumuna(satir: basBilgi.satir, sutun: basBilgi.sutun,
                                                                  konum: sonBilgi.gorunenKonumu),
              basYer <= sonYer, sonYer <= (eski as NSString).length else { return true }
        let yeni = (eski as NSString).replacingCharacters(in: NSRange(location: basYer, length: sonYer - basYer), with: "")
        planla(BekleyenHucre(kimlik: tablo.kimlik, satir: basBilgi.satir, sutun: basBilgi.sutun, parca: basBilgi.parcaIndeksi,
                            metin: yeni, eklemeYeri: basYer, belge: editor.belge.string))
        return true
    }
}
