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

    /// Tablo görseli bu köşeyle başlar. `String.contains` büyük notta metni harf harf tarayıp her
    /// açılışta, boyut değişiminde ve düzenlemede saniyeler harcıyordu; bayt araması yeter.
    static func tabloOlabilirMi(_ metin: String) -> Bool {
        var metin = metin
        return metin.withUTF8 { baytlar in
            // memmem GNU uzantısıdır; Ubuntu 22.04'ün Glibc modülünde görünmez. "┌" = E2 94 8C.
            guard var yer = UnsafeRawPointer(baytlar.baseAddress) else { return false }
            let son = yer + baytlar.count
            while son - yer >= 3, let aday = memchr(yer, 0xE2, son - yer - 2) {
                let konum = UnsafeRawPointer(aday)
                if memcmp(konum, "┌", 3) == 0 { return true }
                yer = konum + 1
            }
            return false
        }
    }

    /// Tabloların kimlik → sarma sınırı haritası (`0` sınırsız demektir). Geçmiş adımları,
    /// konumların hangi genişlikte kaydedildiğini taşır; geri alma o genişliği sessizce
    /// geri yükleyip adımı uyguladıktan sonra güncel sınıra yeniden sarar.
    static func sinirHaritasi(_ metin: NSAttributedString) -> [String: Int] {
        guard tabloOlabilirMi(metin.string) else { return [:] }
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
        guard tabloOlabilirMi(belgeMetni) else { return [] }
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

/// `blokDuzenle` ortak geçişinin sonucu: işlem iptal (tablo bozulmadan uygulanamaz)
/// ya da genişletilmiş aralık/içerik/seçim (belge konumlarında).
enum LinuxTabloBlokUyarlamasi {
    case iptal
    case gecir(kapsam: NSRange, yeni: NSAttributedString, secim: NSRange)
}

private struct BicimIslemi {
    let hucreKonumu: Int
    let delta: Int
}

private struct HucreBicimHaritasi {
    let satir: Int
    let sutun: Int
    let islemler: [BicimIslemi]
}

private enum TabloUyarlamaTuru {
    case bicim([HucreBicimHaritasi])
    case kurtarma(baslangic: (satir: Int, sutun: Int, gorunen: Int)?, eklemeBaslangici: Int,
                   eklemeUzunlugu: Int, degisenUzunluk: Int)
    case ekleme(baslangic: (satir: Int, sutun: Int), bitis: (satir: Int, sutun: Int),
                hucreBas: Int, hucreSon: Int, eklemeBaslangici: Int, eklemeUzunlugu: Int,
                degisenUzunluk: Int)
    case tabloOncesi(eklenenUzunluk: Int)
}

private struct TabloUyarlamaKaydi {
    let kimlik: String
    let eskiModel: TabloModeli
    let yeniModel: TabloModeli
    let eskiSeg: NSAttributedString
    let segTaban: NSRange
    let tur: TabloUyarlamaTuru
}

extension LinuxTablolar {
    /// Görseli modeliyle birebir eşleşmeyenler dahil belgede modelli tüm tablolar.
    static func tumKayitlar(editor: LinuxEditor) -> [LinuxTabloKaydi] {
        editor.belgeyiOku { belge in
            var sonuc: [LinuxTabloKaydi] = []
            belge.enumerateAttribute(kTabloGorselAnahtari, in: NSRange(location: 0, length: belge.length)) { deger, alt, _ in
                guard let id = deger as? String,
                      let model = TabloModeli(oznitelik: belge.attribute(kTabloModeliAnahtari, at: alt.location, effectiveRange: nil)) else { return }
                sonuc.append(LinuxTabloKaydi(aralik: alt, kimlik: id, model: model))
            }
            return sonuc
        }
    }

    /// Görünen hücre konumunun görseldeki karşılığı; parça sınırındaki konum önceki parçanın sonuna gider.
    static func gorselKonumu(model: TabloModeli, satir: Int, sutun: Int, gorunenKonum: Int) -> Int? {
        guard let parcalar = model.hucreParcalari(satir: satir, sutun: sutun) else { return nil }
        // Parça sınırındaki konum sonraki parçanın başına gider; önceki parçanın görsel
        // sonu kesim boşluğunu içermez, geriye çevrilince bir eksik dönerdi.
        for (i, parca) in parcalar.enumerated() {
            let son = NSMaxRange(parca.kaynakAralik)
            if gorunenKonum >= parca.kaynakAralik.location,
               gorunenKonum < son || (i == parcalar.count - 1 && gorunenKonum == son) {
                return parca.gorselAralik.location
                    + min(gorunenKonum - parca.kaynakAralik.location, parca.gorselAralik.length)
            }
        }
        return parcalar.last.map { NSMaxRange($0.gorselAralik) }
    }

    /// Bul-değiştirin hücre hedefleri: görünen aralıklar kaynak modele uygulanır, tablo tek
    /// adımda yeniden çizilir. Dönüş, ilk değişikliğin yeni görseldeki seçim konumu.
    @discardableResult
    static func hucreleriDegistir(editor: LinuxEditor, kimlik: String,
                                   degisiklikler: [(satir: Int, sutun: Int, gorunenAralik: NSRange, yeni: String)]) -> NSRange? {
        guard let kayit = tumKayitlar(editor: editor).first(where: { $0.kimlik == kimlik }) else { return nil }
        let tutarli = editor.belgeyiOku { belge in
            kayit.aralik.location >= 0 && NSMaxRange(kayit.aralik) <= belge.length
                && (belge.string as NSString).substring(with: kayit.aralik) == kayit.model.gorsel().metin
        }
        guard tutarli else { return nil }
        var hucrelereGore: [Int: [(gorunenAralik: NSRange, yeni: String)]] = [:]
        for degisiklik in degisiklikler {
            hucrelereGore[degisiklik.satir * kayit.model.sutunSayisi + degisiklik.sutun, default: []]
                .append((degisiklik.gorunenAralik, degisiklik.yeni))
        }
        var model = kayit.model
        for (flat, liste) in hucrelereGore {
            let satir = flat / kayit.model.sutunSayisi, sutun = flat % kayit.model.sutunSayisi
            guard var metin = kayit.model.hucre(satir: satir, sutun: sutun) else { return nil }
            for degisiklik in liste.sorted(by: { $0.gorunenAralik.location > $1.gorunenAralik.location }) {
                guard let bas = kayit.model.gorunenKonumdanHucreKonumuna(satir: satir, sutun: sutun,
                                                                          konum: degisiklik.gorunenAralik.location),
                      let son = kayit.model.gorunenKonumdanHucreKonumuna(satir: satir, sutun: sutun,
                                                                          konum: NSMaxRange(degisiklik.gorunenAralik)),
                      bas <= son, son <= (metin as NSString).length else { return nil }
                metin = (metin as NSString).replacingCharacters(
                    in: NSRange(location: bas, length: son - bas), with: degisiklik.yeni)
            }
            guard model.hucreyiGuncelle(satir: satir, sutun: sutun, metin: metin) else { return nil }
        }
        guard model.markdown() != kayit.model.markdown(),
              let ilk = degisiklikler.min(by: { $0.gorunenAralik.location < $1.gorunenAralik.location }) else { return nil }
        model = guncelSinirli(model, editor: editor)
        guard let gorunenSon = gorselKonumu(model: model, satir: ilk.satir, sutun: ilk.sutun,
                                            gorunenKonum: ilk.gorunenAralik.location + (ilk.yeni as NSString).length)
        else { return nil }
        let secim = NSRange(location: kayit.aralik.location + gorunenSon, length: 0)
        editor.aralikDegistir(kayit.aralik, ile: tabloModeliGorseliUret(model, kimlik: kimlik), secim: secim)
        return secim
    }

    /// Ortak geçiş: `blokDuzenle`den geçen her programatik değişiklik burada tabloya işlenir.
    /// Tam kapsanan tablo (silme, geri alma, hücre kaydı) olduğu gibi geçer (`nil`); kısmen
    /// dokunulan tablo görselden kurtarma ya da mantıksal ekleme ile modele yazılır ve
    /// aralık tabloyu kapsayacak genişletilip tek adımda uygulanır. İkisi de olmazsa işlem
    /// iptal edilir; görsel/metinsel bozulma sessizce kayda girmez.
    static func blokDuzenlemeyiUyarla(editor: LinuxEditor, kapsam: NSRange, eklenecek: NSAttributedString,
                                      aralik: NSRange, yeni: NSAttributedString,
                                      secim: NSRange) -> LinuxTabloBlokUyarlamasi? {
        let tumKayitlar = tumKayitlar(editor: editor)
        guard !tumKayitlar.isEmpty else { return nil }
        let kapsamSonu = NSMaxRange(kapsam)
        let dokunulan = tumKayitlar.filter {
            NSIntersectionRange($0.aralik, kapsam).length > 0
                && !(kapsam.location <= $0.aralik.location && kapsamSonu >= NSMaxRange($0.aralik))
        }
        guard !dokunulan.isEmpty else { return nil }
        var birlesim = kapsam
        for kayit in dokunulan { birlesim = NSUnionRange(birlesim, kayit.aralik) }
        let eskiBirlesim: NSAttributedString = editor.belgeyiOku { $0.attributedSubstring(from: birlesim) }
        guard eskiBirlesim.length == birlesim.length else { return nil }
        let taban = NSMutableAttributedString(attributedString: eskiBirlesim)
        let delta = eklenecek.length - kapsam.length
        taban.replaceCharacters(in: NSRange(location: kapsam.location - birlesim.location, length: kapsam.length),
                                with: eklenecek)
        func tabana(_ p: Int) -> Int {
            if p <= kapsam.location { return p - birlesim.location }
            if p >= kapsamSonu { return p - birlesim.location + delta }
            let yerel = p - kapsam.location
            let bas = aralik.location - kapsam.location, son = bas + aralik.length
            if yerel <= bas { return kapsam.location - birlesim.location + yerel }
            if yerel >= son { return kapsam.location - birlesim.location + yerel - aralik.length + yeni.length }
            return kapsam.location - birlesim.location + bas + yeni.length
        }
        func segBilgisi(kayit: LinuxTabloKaydi) -> (bas: Int, son: Int, degisenBas: Int, degisenSon: Int) {
            let bas = tabana(kayit.aralik.location), son = tabana(NSMaxRange(kayit.aralik))
            let dBas = min(max(aralik.location, kayit.aralik.location), NSMaxRange(kayit.aralik))
            let dSon = min(max(NSMaxRange(aralik), kayit.aralik.location), NSMaxRange(kayit.aralik))
            return (bas, son, dBas, dSon)
        }
        // LF dışındaki ayraç görünen metinde dört birimlik `<br>` olur; kurtarma
        // dalı imleci ham uzunluk kadar ilerletip yanlış yere düşürür. Önce ekleme denenir,
        // tek hücreye sığmayan değişiklik yine kurtarmaya kalır.
        let ayracVar = yeni.string.unicodeScalars.contains { $0 != "\n" && TabloModeli.satirAyraclari.contains($0) }
        var kayitlar: [TabloUyarlamaKaydi] = []
        for kayit in dokunulan {
            let (segBas, segSon, dBas, dSon) = segBilgisi(kayit: kayit)
            guard segBas >= 0, segSon >= segBas, segSon <= taban.length else { return .iptal }
            let segAralik = NSRange(location: segBas, length: segSon - segBas)
            let seg = taban.attributedSubstring(from: segAralik)
            let eskiSeg: NSAttributedString = editor.belgeyiOku { $0.attributedSubstring(from: kayit.aralik) }
            if seg.isEqual(to: eskiSeg) { continue }
            // Eklenen parçanın tabandaki yeri: başlangıcı eski konumundan, uzunluğu yeni metinden.
            let eklemeBasTaban = tabana(aralik.location)
            let eklemeBaslangici = min(max(eklemeBasTaban - segBas, 0), segAralik.length)
            let eklemeUzunlugu = max(0, min(eklemeBasTaban + yeni.length, segSon) - max(eklemeBasTaban, segBas))
            let degisenUzunluk = dSon - dBas
            if seg.string == eskiSeg.string {
                let (model, harita) = bicimModeli(model: kayit.model, eski: eskiSeg, yeni: seg)
                    ?? (kayit.model, [HucreBicimHaritasi]())
                kayitlar.append(TabloUyarlamaKaydi(kimlik: kayit.kimlik, eskiModel: kayit.model,
                                                    yeniModel: guncelSinirli(model, editor: editor),
                                                    eskiSeg: eskiSeg, segTaban: segAralik, tur: .bicim(harita)))
            } else if aralik.length == 0, aralik.location == kayit.aralik.location {
                kayitlar.append(TabloUyarlamaKaydi(kimlik: kayit.kimlik, eskiModel: kayit.model,
                                                    yeniModel: kayit.model, eskiSeg: eskiSeg,
                                                    segTaban: segAralik,
                                                    tur: .tabloOncesi(eklenenUzunluk: yeni.length)))
            } else if !ayracVar || eklemeModeli(model: kayit.model, tabloAralik: kayit.aralik, aralik: aralik, yeni: yeni) == nil,
                      let kurtarilan = tabloModeliniGorseldenKurtar(kayit.model, gorselMetni: seg.string) {
                let bilgi = kayit.model.hucreKonumu(gorselKonumu: dBas - kayit.aralik.location)
                kayitlar.append(TabloUyarlamaKaydi(
                    kimlik: kayit.kimlik, eskiModel: kayit.model,
                    yeniModel: guncelSinirli(kurtarilan, editor: editor), eskiSeg: eskiSeg,
                    segTaban: segAralik,
                    tur: .kurtarma(baslangic: bilgi.map { ($0.satir, $0.sutun, $0.gorunenKonumu) },
                                   eklemeBaslangici: eklemeBaslangici, eklemeUzunlugu: eklemeUzunlugu,
                                   degisenUzunluk: degisenUzunluk)))
            } else if let ekleme = eklemeModeli(model: kayit.model, tabloAralik: kayit.aralik,
                                                aralik: aralik, yeni: yeni) {
                kayitlar.append(TabloUyarlamaKaydi(
                    kimlik: kayit.kimlik, eskiModel: ekleme.eskiModel,
                    yeniModel: guncelSinirli(ekleme.model, editor: editor), eskiSeg: eskiSeg,
                    segTaban: segAralik,
                    tur: .ekleme(baslangic: ekleme.baslangic, bitis: ekleme.bitis,
                                  hucreBas: ekleme.hucreBas, hucreSon: ekleme.hucreSon,
                                  eklemeBaslangici: eklemeBaslangici, eklemeUzunlugu: eklemeUzunlugu,
                                  degisenUzunluk: degisenUzunluk)))
            } else {
                return .iptal
            }
        }
        guard !kayitlar.isEmpty else { return nil }
        let sonTaban = NSMutableAttributedString(attributedString: taban)
        var deltalar: [Int: Int] = [:]
        let siraliKayitlar = kayitlar.enumerated().sorted {
            $0.element.segTaban.location > $1.element.segTaban.location
        }
        for (sira, kayit) in siraliKayitlar {
            let yeniSeg: NSAttributedString
            if case let .tabloOncesi(uzunluk) = kayit.tur {
                let parca = NSMutableAttributedString(string: "")
                let tabanSeg = taban.attributedSubstring(from: NSRange(location: kayit.segTaban.location, length: uzunluk))
                parca.append(tabanSeg)
                parca.append(NSAttributedString(string: "\n"))
                parca.append(kayit.eskiSeg)
                yeniSeg = parca
            } else {
                yeniSeg = tabloModeliGorseliUret(kayit.yeniModel, kimlik: kayit.kimlik)
            }
            deltalar[sira] = yeniSeg.length - kayit.segTaban.length
            sonTaban.replaceCharacters(in: kayit.segTaban, with: yeniSeg)
        }
        // Seçim: önce ekleme üzerinden tabana, sonra tabloların yeniden çizimi üzerinden eşlenir.
        func segIci(_ konum: Int, _ kayit: TabloUyarlamaKaydi, baslangicMi: Bool) -> Int {
            let eski = kayit.eskiModel, yeniModel = kayit.yeniModel
            func goruneCevir(_ gorunen: Int, _ satir: Int, _ sutun: Int) -> Int {
                gorselKonumu(model: yeniModel, satir: satir, sutun: sutun, gorunenKonum: gorunen)
                    ?? min(konum, (yeniModel.gorsel().metin as NSString).length)
            }
            switch kayit.tur {
            case let .bicim(haritalar):
                guard let bilgi = eski.hucreKonumu(gorselKonumu: konum) else { return konum }
                guard let hucrePos = eski.gorunenKonumdanHucreKonumuna(satir: bilgi.satir, sutun: bilgi.sutun,
                                                                       konum: bilgi.gorunenKonumu) else { return konum }
                var yeniHucrePos = hucrePos
                if let harita = haritalar.first(where: { $0.satir == bilgi.satir && $0.sutun == bilgi.sutun }) {
                    yeniHucrePos = bicimKonumu(hucrePos, islemler: harita.islemler, baslangicMi: baslangicMi)
                }
                guard let gorunen = yeniModel.hucreKonumundanGorunenKonumuna(satir: bilgi.satir, sutun: bilgi.sutun,
                                                                             konum: yeniHucrePos) else { return konum }
                return goruneCevir(gorunen, bilgi.satir, bilgi.sutun)
            case let .kurtarma(baslangic, eklemeBaslangici, eklemeUzunlugu, degisenUzunluk):
                if konum < eklemeBaslangici {
                    guard let bilgi = eski.hucreKonumu(gorselKonumu: konum) else { return konum }
                    return goruneCevir(bilgi.gorunenKonumu, bilgi.satir, bilgi.sutun)
                }
                if konum > eklemeBaslangici + eklemeUzunlugu {
                    let eskiOffset = konum - eklemeUzunlugu + degisenUzunluk
                    guard let bilgi = eski.hucreKonumu(gorselKonumu: eskiOffset) else { return konum }
                    return goruneCevir(bilgi.gorunenKonumu, bilgi.satir, bilgi.sutun)
                }
                if let baslangic {
                    return goruneCevir(baslangic.gorunen + (konum - eklemeBaslangici),
                                       baslangic.satir, baslangic.sutun)
                }
                return konum
            case let .ekleme(baslangic, bitis, hucreBas, hucreSon, eklemeBaslangici, eklemeUzunlugu, degisenUzunluk):
                if konum < eklemeBaslangici {
                    guard let bilgi = eski.hucreKonumu(gorselKonumu: konum) else { return konum }
                    return goruneCevir(bilgi.gorunenKonumu, bilgi.satir, bilgi.sutun)
                }
                if konum > eklemeBaslangici + eklemeUzunlugu {
                    let eskiOffset = konum - eklemeUzunlugu + degisenUzunluk
                    guard let bilgi = eski.hucreKonumu(gorselKonumu: eskiOffset) else { return konum }
                    if bilgi.satir == bitis.satir && bilgi.sutun == bitis.sutun,
                       let hucrePos = eski.gorunenKonumdanHucreKonumuna(satir: bilgi.satir, sutun: bilgi.sutun,
                                                                        konum: bilgi.gorunenKonumu) {
                        let yeniHucrePos = max(0, hucrePos - hucreSon)
                        if let gorunen = yeniModel.hucreKonumundanGorunenKonumuna(satir: bilgi.satir, sutun: bilgi.sutun,
                                                                                  konum: yeniHucrePos) {
                            return goruneCevir(gorunen, bilgi.satir, bilgi.sutun)
                        }
                    }
                    return goruneCevir(bilgi.gorunenKonumu, bilgi.satir, bilgi.sutun)
                }
                let yeniHucrePos = hucreBas + min(konum - eklemeBaslangici, eklemeUzunlugu)
                if let gorunen = yeniModel.hucreKonumundanGorunenKonumuna(satir: baslangic.satir, sutun: baslangic.sutun,
                                                                          konum: yeniHucrePos) {
                    return goruneCevir(gorunen, baslangic.satir, baslangic.sutun)
                }
                return konum
            case let .tabloOncesi(uzunluk):
                return konum <= uzunluk ? konum : konum + 1
            }
        }
        func secimiHaritala(_ konum: Int, baslangicMi: Bool) -> Int {
            // Hedef seçim blokDuzenle sözleşmesinde ekleme sonrası belge konumlarındadır;
            // taban da ekleme sonrası parçadır, eşleme yalnızca tablo çizimlerinden geçer.
            if konum < birlesim.location { return konum }
            if konum >= birlesim.location + taban.length {
                return konum + (sonTaban.length - taban.length)
            }
            var sonuc = konum - birlesim.location
            for (sira, kayit) in siraliKayitlar {
                let seg = kayit.segTaban
                if sonuc < seg.location { continue }
                if sonuc >= NSMaxRange(seg) { sonuc += deltalar[sira] ?? 0; continue }
                sonuc = seg.location + segIci(sonuc - seg.location, kayit, baslangicMi: baslangicMi)
            }
            return birlesim.location + sonuc
        }
        let basFinal = secimiHaritala(secim.location, baslangicMi: true)
        let sonFinal = secimiHaritala(NSMaxRange(secim), baslangicMi: false)
        let belgeUzunlugu = editor.belgeyiOku { $0.length } - birlesim.length + sonTaban.length
        let sinirliBas = min(max(basFinal, 0), belgeUzunlugu)
        let sonSecim = NSRange(location: sinirliBas,
                               length: max(0, min(sonFinal, belgeUzunlugu) - sinirliBas))
        return .gecir(kapsam: birlesim, yeni: sonTaban, secim: sonSecim)
    }

    private static func guncelSinirli(_ model: TabloModeli, editor: LinuxEditor) -> TabloModeli {
        enCokKarakterSutunu(editor: editor).map { model.sinirlayarak($0) } ?? model
    }

    /// Hücreye eklenen metin düzleştirilir: görsel/bağlantı Markdown yazılışına döner,
    /// öteki zengin biçim düz metin kalır (ana dalda görselden çözülen hâle en yakın).
    private static func duzMetin(_ metin: NSAttributedString) -> String {
        var goruntuVar = false, bagVar = false
        metin.enumerateAttributes(in: NSRange(location: 0, length: metin.length)) { o, _, dur in
            if o[kGorselAnahtari] != nil { goruntuVar = true }
            if o[kBaglantiAnahtari] != nil { bagVar = true }
            if goruntuVar && bagVar { dur.pointee = true }
        }
        if goruntuVar {
            var sonuc = markdownMetniUret(metin)
            while sonuc.hasPrefix("\n") || sonuc.hasPrefix("\r") { sonuc.removeFirst() }
            while sonuc.hasSuffix("\n") || sonuc.hasSuffix("\r") { sonuc.removeLast() }
            return sonuc
        }
        return bagVar ? markdownMetniUret(metin) : metin.string
    }

    private struct EklemeSonucu {
        let eskiModel: TabloModeli
        let model: TabloModeli
        let baslangic: (satir: Int, sutun: Int)
        let bitis: (satir: Int, sutun: Int)
        let hucreBas: Int
        let hucreSon: Int
    }

    /// Mantıksal ekleme: aralık uçları aynı hücrenin konumlarına eşlenir. Satır sonu `<br>` olur,
    /// `|` ve `\` hücre yazımında kaçışlanır (`hucreyiGuncelle`).
    private static func eklemeModeli(model: TabloModeli, tabloAralik: NSRange, aralik: NSRange,
                                     yeni: NSAttributedString) -> EklemeSonucu? {
        let eklenen = duzMetin(yeni)
        guard let basBilgi = model.hucreKonumu(gorselKonumu: aralik.location - tabloAralik.location) else { return nil }
        let sonBilgi = aralik.length == 0 ? basBilgi
            : model.hucreKonumu(gorselKonumu: NSMaxRange(aralik) - tabloAralik.location)
        guard let sonBilgi,
              let basYer = model.gorunenKonumdanHucreKonumuna(satir: basBilgi.satir, sutun: basBilgi.sutun,
                                                              konum: basBilgi.gorunenKonumu),
              let sonYer = model.gorunenKonumdanHucreKonumuna(satir: sonBilgi.satir, sutun: sonBilgi.sutun,
                                                              konum: sonBilgi.gorunenKonumu) else { return nil }
        let basIndeks = basBilgi.satir * model.sutunSayisi + basBilgi.sutun
        let sonIndeks = sonBilgi.satir * model.sutunSayisi + sonBilgi.sutun
        // Hücreler arası seçim reddedilir: sarılmış tabloda iki uç arasında seçilmemiş satırlar da
        // vardır, değiştirmek onları silerdi. Klavyeyle silme (`sil`) de aynı seçimi yok sayar.
        guard basIndeks == sonIndeks else { return nil }
        func hucre(_ r: Int, _ c: Int) -> String { model.hucre(satir: r, sutun: c) ?? "" }
        var degisiklikler: [(satir: Int, sutun: Int, metin: String)] = []
        let eskiMetin = hucre(basBilgi.satir, basBilgi.sutun)
        guard basYer <= sonYer, sonYer <= (eskiMetin as NSString).length else { return nil }
        degisiklikler.append((basBilgi.satir, basBilgi.sutun,
                              (eskiMetin as NSString).replacingCharacters(
                                  in: NSRange(location: basYer, length: sonYer - basYer), with: eklenen)))
        var sonuc = model
        for degisiklik in degisiklikler {
            guard sonuc.hucreyiGuncelle(satir: degisiklik.satir, sutun: degisiklik.sutun,
                                         metin: degisiklik.metin) else { return nil }
        }
        return EklemeSonucu(eskiModel: model, model: sonuc,
                            baslangic: (basBilgi.satir, basBilgi.sutun),
                            bitis: (sonBilgi.satir, sonBilgi.sutun),
                            hucreBas: basYer, hucreSon: sonYer)
    }

    private static func bicimKonumu(_ konum: Int, islemler: [BicimIslemi], baslangicMi: Bool) -> Int {
        var sonuc = konum, prefix = 0
        for islem in islemler.sorted(by: { $0.hucreKonumu < $1.hucreKonumu }) {
            if islem.delta > 0 {
                let etkili = baslangicMi ? islem.hucreKonumu <= konum : islem.hucreKonumu < konum
                if etkili { sonuc += islem.delta }
            } else {
                let son = islem.hucreKonumu - islem.delta
                if konum >= son { sonuc += islem.delta }
                else if konum > islem.hucreKonumu { sonuc = islem.hucreKonumu + prefix }
            }
            prefix += islem.delta
        }
        return max(0, sonuc)
    }

    /// Yalnızca öznitelik farkı: hücre kaynak metnine Markdown işareti olarak işlenir —
    /// kalın/italik/çizili/vurgu/kod `**`/`*`/`~~`/`==`/`` ` ``, bağlantı `[metin](url)`.
    /// İşaret zaten kaynakta varsa kaldırma gibi davranılır (görsel öznitelik kaynağı yansıtmaz).
    private static func bicimModeli(model: TabloModeli, eski: NSAttributedString, yeni: NSAttributedString)
        -> (model: TabloModeli, haritalar: [HucreBicimHaritasi])? {
        guard eski.string == yeni.string, eski.length > 0 else { return nil }
        typealias Oz = [NSAttributedString.Key: Any]
        func etkin(_ o: Oz, _ anahtar: NSAttributedString.Key) -> Bool {
            if anahtar == kKalinAnahtari { return (o[anahtar] as? Bool) == true || o[kBaslikSeviyesiAnahtari] != nil }
            if anahtar == kBaglantiAnahtari { return o[anahtar] != nil }
            return (o[anahtar] as? Bool) == true
        }
        let anahtarlar: [NSAttributedString.Key] = [kKalinAnahtari, kItalikAnahtari, kUstuCiziliAnahtari,
                                                    kVurguAnahtari, kSatirIciKodAnahtari, kBaglantiAnahtari]
        var sinirlar: Set<Int> = [0, eski.length]
        for metin in [eski, yeni] {
            metin.enumerateAttributes(in: NSRange(location: 0, length: metin.length)) { _, alt, _ in
                sinirlar.insert(alt.location); sinirlar.insert(NSMaxRange(alt))
            }
        }
        struct Fark { let anahtar: NSAttributedString.Key; let aralik: NSRange; let aktif: Bool; let deger: Any? }
        var farklar: [Fark] = []
        let noktalar = sinirlar.sorted()
        for i in 0..<max(0, noktalar.count - 1) {
            let aralik = NSRange(location: noktalar[i], length: noktalar[i + 1] - noktalar[i])
            guard aralik.length > 0 else { continue }
            let oe = eski.attributes(at: aralik.location, effectiveRange: nil)
            let oy = yeni.attributes(at: aralik.location, effectiveRange: nil)
            for anahtar in anahtarlar where etkin(oe, anahtar) != etkin(oy, anahtar) {
                farklar.append(Fark(anahtar: anahtar, aralik: aralik, aktif: etkin(oy, anahtar), deger: oy[anahtar]))
            }
        }
        guard !farklar.isEmpty else { return nil }
        // Bitişik fark parçaları (parça arası çerçeve/dolgu dahil) tek aralığa birleşir;
        // ayrı işlenirse aynı hücreye çakışan işaretler birbirini geri alır.
        var farklarBirlesik: [Fark] = []
        for fark in farklar.sorted(by: { ($0.anahtar.rawValue, $0.aralik.location) < ($1.anahtar.rawValue, $1.aralik.location) }) {
            if let son = farklarBirlesik.last, son.anahtar == fark.anahtar, son.aktif == fark.aktif,
               NSMaxRange(son.aralik) == fark.aralik.location {
                farklarBirlesik[farklarBirlesik.count - 1] = Fark(
                    anahtar: son.anahtar,
                    aralik: NSRange(location: son.aralik.location,
                                     length: NSMaxRange(fark.aralik) - son.aralik.location),
                    aktif: son.aktif, deger: son.deger)
            } else {
                farklarBirlesik.append(fark)
            }
        }
        farklar = farklarBirlesik
        struct HucreIslemi { let bas: Int; let son: Int; let anahtar: NSAttributedString.Key; let aktif: Bool; let deger: Any? }
        var hucreIslemleri: [Int: [HucreIslemi]] = [:]
        for fark in farklar {
            guard let basBilgi = model.hucreKonumu(gorselKonumu: fark.aralik.location),
                  let sonBilgi = model.hucreKonumu(gorselKonumu: NSMaxRange(fark.aralik)) else { continue }
            let basIndeks = basBilgi.satir * model.sutunSayisi + basBilgi.sutun
            let sonIndeks = sonBilgi.satir * model.sutunSayisi + sonBilgi.sutun
            guard basIndeks <= sonIndeks else { continue }
            for indeks in basIndeks...sonIndeks {
                let r = indeks / model.sutunSayisi, c = indeks % model.sutunSayisi
                guard let gorunen = model.gorunenMetin(satir: r, sutun: c) else { continue }
                let basGorunen = indeks == basIndeks ? basBilgi.gorunenKonumu : 0
                let sonGorunen = indeks == sonIndeks ? sonBilgi.gorunenKonumu : (gorunen as NSString).length
                guard let bas = model.gorunenKonumdanHucreKonumuna(satir: r, sutun: c, konum: basGorunen),
                      let son = model.gorunenKonumdanHucreKonumuna(satir: r, sutun: c, konum: sonGorunen),
                      bas <= son else { continue }
                hucreIslemleri[indeks, default: []].append(
                    HucreIslemi(bas: bas, son: son, anahtar: fark.anahtar, aktif: fark.aktif, deger: fark.deger))
            }
        }
        guard !hucreIslemleri.isEmpty else { return nil }
        func isaretBilgisi(_ anahtar: NSAttributedString.Key) -> String? {
            switch anahtar {
            case kKalinAnahtari: return "**"
            case kItalikAnahtari: return "*"
            case kUstuCiziliAnahtari: return "~~"
            case kVurguAnahtari: return "=="
            case kSatirIciKodAnahtari: return "`"
            default: return nil
            }
        }
        var sonuc = model
        var haritalar: [HucreBicimHaritasi] = []
        for (indeks, islemler) in hucreIslemleri {
            let r = indeks / model.sutunSayisi, c = indeks % model.sutunSayisi
            guard let orijinal = model.hucre(satir: r, sutun: c) else { continue }
            var metin = orijinal
            var kaydedilen: [BicimIslemi] = []
            for islem in islemler.sorted(by: { $0.bas > $1.bas }) {
                let ns = metin as NSString
                let b = min(max(islem.bas, 0), ns.length), e = min(max(islem.son, b), ns.length)
                guard e > b else { continue }
                if let isaret = isaretBilgisi(islem.anahtar) {
                    let m = (isaret as NSString).length
                    let sarili = b >= m && e + m <= ns.length
                        && ns.substring(with: NSRange(location: b - m, length: m)) == isaret
                        && ns.substring(with: NSRange(location: e, length: m)) == isaret
                    // Seçim işaretleri de kapsıyorsa iç işaretler kaldırılır (var olan biçim kapanır).
                    let icindeSarili = e - b > 2 * m
                        && ns.substring(with: NSRange(location: b, length: m)) == isaret
                        && ns.substring(with: NSRange(location: e - m, length: m)) == isaret
                    if islem.aktif && icindeSarili {
                        metin = ns.replacingCharacters(in: NSRange(location: e - m, length: m), with: "")
                        metin = (metin as NSString).replacingCharacters(in: NSRange(location: b, length: m), with: "")
                        kaydedilen.append(BicimIslemi(hucreKonumu: b, delta: -m))
                        kaydedilen.append(BicimIslemi(hucreKonumu: e - m, delta: -m))
                    } else if islem.aktif && !sarili {
                        metin = ns.replacingCharacters(in: NSRange(location: e, length: 0), with: isaret)
                        metin = (metin as NSString).replacingCharacters(in: NSRange(location: b, length: 0), with: isaret)
                        kaydedilen.append(BicimIslemi(hucreKonumu: b, delta: m))
                        kaydedilen.append(BicimIslemi(hucreKonumu: e, delta: m))
                    } else if sarili {
                        metin = ns.replacingCharacters(in: NSRange(location: e, length: m), with: "")
                        metin = (metin as NSString).replacingCharacters(in: NSRange(location: b - m, length: m), with: "")
                        kaydedilen.append(BicimIslemi(hucreKonumu: b - m, delta: -m))
                        kaydedilen.append(BicimIslemi(hucreKonumu: e, delta: -m))
                    }
                } else if islem.anahtar == kBaglantiAnahtari {
                    let url = (islem.deger as? URL)?.absoluteString ?? ""
                    func bagSarili(_ ns: NSString, _ b: Int, _ e: Int) -> (bas: Int, son: Int)? {
                        guard b >= 1, (ns.character(at: b - 1) == 91) else { return nil }
                        let suffix = ns.substring(from: e) as NSString
                        guard suffix.hasPrefix("](") else { return nil }
                        let kapan = suffix.range(of: ")")
                        guard kapan.location != NSNotFound else { return nil }
                        return (b - 1, e + NSMaxRange(kapan))
                    }
                    if islem.aktif {
                        let bosluklu = url.contains(")") || url.contains(" ") || url.isEmpty
                        if !bosluklu, bagSarili(ns, b, e) == nil {
                            let acilis = "](" + url + ")"
                            metin = ns.replacingCharacters(in: NSRange(location: e, length: 0), with: acilis)
                            metin = (metin as NSString).replacingCharacters(in: NSRange(location: b, length: 0), with: "[")
                            kaydedilen.append(BicimIslemi(hucreKonumu: b, delta: 1))
                            kaydedilen.append(BicimIslemi(hucreKonumu: e, delta: (acilis as NSString).length))
                        }
                    } else if let aralik = bagSarili(ns, b, e) {
                        metin = ns.replacingCharacters(
                            in: NSRange(location: e, length: aralik.son - e), with: "")
                        metin = (metin as NSString).replacingCharacters(
                            in: NSRange(location: aralik.bas, length: 1), with: "")
                        kaydedilen.append(BicimIslemi(hucreKonumu: aralik.bas, delta: -1))
                        kaydedilen.append(BicimIslemi(hucreKonumu: e, delta: -(aralik.son - e)))
                    }
                }
            }
            if metin != orijinal {
                guard sonuc.hucreyiGuncelle(satir: r, sutun: c, metin: metin) else { return nil }
                haritalar.append(HucreBicimHaritasi(satir: r, sutun: c, islemler: kaydedilen))
            }
        }
        guard !haritalar.isEmpty else { return nil }
        return (sonuc, haritalar)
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
            kendiBelgesi = editor.belgeMetni
            return
        }
        // Görsel, modelin taşıdığı sınırla kurulur; sınırsız tam yeniden ayrıştırma sarımı bozar.
        if let sinir = enCokKarakterSutunu() { tablo.model = tablo.model.sinirlayarak(sinir) }
        let yeni = tabloModeliGorseliUret(tablo.model, kimlik: tablo.kimlik)
        let alt = tablo.model.hucreAraligi(satir: satir, sutun: sutun) ?? NSRange(location: 0, length: 0)
        uygulaniyor = true
        editor.aralikDegistir(tablo.aralik, ile: yeni, secim: NSRange(location: tablo.aralik.location + alt.location, length: 0))
        kendiBelgesi = editor.belgeMetni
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
        if editor?.belgeMetni == kendiBelgesi { konumlandir(); return }
        guard let tablo = etkin(), let metin = tablo.model.hucre(satir: satir, sutun: sutun) else { kapat(); return }
        if String(cString: gtk_editable_get_text(OpaquePointer(giris.widget))) != metin {
            // Metni ayarlamak imleci başa alır; ertelenmiş yenileme konumu bozmasın.
            let konum = gtk_editable_get_position(OpaquePointer(giris.widget))
            giris.metniAyarla(metin)
            gtk_editable_set_position(OpaquePointer(giris.widget), konum)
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
        guard editor.belgeyiOku({ LinuxTablolar.tabloOlabilirMi($0.string) }) else { return }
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
        if giris != nil { kendiBelgesi = editor.belgeMetni }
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
    /// `hucre()` metnindeki UTF-16 konumunu `gtk_editable_set_position`in saydığı
    /// Unicode skaler konumuna çevirir; `nil` sonda, aralık dışı değer uçlarda kalır.
    private func skalerKonumu(_ metin: String, utf16Konumu: Int?) -> Int32 {
        guard let utf16Konumu else { return -1 }
        let hedef = min(max(utf16Konumu, 0), (metin as NSString).length)
        var gecilen = 0, sonuc = 0
        for skaler in metin.unicodeScalars {
            let genislik = skaler.value > 0xFFFF ? 2 : 1
            guard gecilen + genislik <= hedef else { break }
            gecilen += genislik; sonuc += 1
        }
        return Int32(sonuc)
    }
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
                  editor.acikURL == url, editor.nesil == nesil, editor.belgeMetni == islem.belge,
                  let tablo = self.tablolar().first(where: { $0.kimlik == islem.kimlik }) else { return }
            if self.etkilesim == odakNesli {
                self.ac(tablo, satir: islem.satir, sutun: islem.sutun, parcaIndeksi: islem.parca, tumunuSec: false)
                self.giris?.metniAyarla(islem.metin)
                self.kaydet(islem.metin)
                if let giris = self.giris {
                    gtk_editable_set_position(OpaquePointer(giris.widget), self.skalerKonumu(islem.metin, utf16Konumu: islem.eklemeYeri))
                }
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
           islem.belge == editor.belgeMetni, let yer = islem.eklemeYeri {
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
                            metin: yeni, eklemeYeri: yer + (metin as NSString).length, belge: editor.belgeMetni))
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
        // `<br>`nin herhangi bir karakterine dokunan silme satır sonunun tamamını siler: son uç
        // işaretin ortasındaysa sonrasına yuvarlanır (baş uç zaten öncesi sayılır). İki ucu aynı
        // görünen konuma düşen aralık yalnız dolgu/çerçevedir; hiçbir şey silinmez.
        var silmeSonu = sonYer
        let sonGorunen = sonBilgi.gorunenKonumu
        if sonGorunen > basBilgi.gorunenKonumu,
           let gorunen = tablo.model.gorunenMetin(satir: basBilgi.satir, sutun: basBilgi.sutun) as NSString?,
           let br = (1...3).map({ sonGorunen - $0 }).first(where: {
               $0 >= 0 && $0 + 4 <= gorunen.length && gorunen.substring(with: NSRange(location: $0, length: 4)) == "<br>"
           }),
           let yer = tablo.model.gorunenKonumdanHucreKonumuna(satir: basBilgi.satir, sutun: basBilgi.sutun, konum: br + 4) {
            silmeSonu = yer
        }
        let yeni = (eski as NSString).replacingCharacters(in: NSRange(location: basYer, length: silmeSonu - basYer), with: "")
        planla(BekleyenHucre(kimlik: tablo.kimlik, satir: basBilgi.satir, sutun: basBilgi.sutun, parca: basBilgi.parcaIndeksi,
                            metin: yeni, eklemeYeri: basYer, belge: editor.belgeMetni))
        return true
    }
}
