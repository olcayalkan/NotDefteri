import AppKit
import NotDefteriCekirdek

/// Kopyalanan seçimi notun kendi biçiminde (Markdown + kaynak klasör)
/// taşıyan özel pano tipi.
///
/// NSTextView seçimi RTFD olarak panoya yazar, ama RTFD iki şeyi kaybediyor:
/// görsellerin `ResimEki` kimliği (dosya yolu + bağ) ve başlık düzeyi gibi
/// özel öznitelikler. Sonuçta başka sayfaya yapıştırılan görsel kaydedilirken
/// `![](...)` bağı üretilmiyor, görsel sessizce kayboluyordu. Bu yüzden
/// kopyalarken seçimi Markdown'a çevirip kaynak sayfanın klasörüyle birlikte
/// panoya koyuyoruz; yapıştırmada görsel dosyaları hedef sayfaya kopyalanıyor.
let kNotPanoTipi = NSPasteboard.PasteboardType("tr.notdefteri.icerik")

/// HTML içe aktarıcı uzak görselleri ana thread'de indirir; bu süreden sonra vazgeçilir.
// ponytail: bu süreyi aşan sayfada görsel ve biçim düşer, metin kalır; görsel kaybı şikâyeti
// gelirse uzak görseller içe aktarmadan ayrılıp arka planda indirilmeli.
private let kHtmlIceAktarmaSuresi: TimeInterval = 1.5

/// İçe aktarıcının ağdan indireceği kaynak (uzak görsel, stil dosyası) var mı.
func htmlUzakKaynakIceriyor(_ veri: Data) -> Bool {
    String(decoding: veri, as: UTF8.self).range(
        of: #"(src\s*=\s*["']?\s*(https?:)?//)|(<link\b)|(url\(\s*["']?\s*(https?:)?//)"#,
        options: [.regularExpression, .caseInsensitive]) != nil
}

/// HTML içe aktarıcının ilk çalışması WebKit'i yükler (~500 ms). Kullanıcı uygulamadan ilk
/// ayrıldığında bir kez çalıştırılır: dışarıdan kopyalamadan önce biter ve yazarken takılma olmaz.
func htmlIceAktariciniIsit() {
    _ = try? NSAttributedString(data: Data("<p></p>".utf8),
                                options: [.documentType: NSAttributedString.DocumentType.html,
                                          .characterEncoding: String.Encoding.utf8.rawValue],
                                documentAttributes: nil)
}

/// Not biçimindeki kopyayı panoya söz olarak verir; yalnızca okunurken üretilir.
private final class NotPanoSahibi: NSObject, NSPasteboardTypeOwner {
    let uret: () -> [String: Any]?
    init(uret: @escaping () -> [String: Any]?) { self.uret = uret }
    func pasteboard(_ sender: NSPasteboard, provideDataForType type: NSPasteboard.PasteboardType) {
        if let bilgi = uret() { sender.setPropertyList(bilgi, forType: type) }
    }
}

/// AppKit HTML pano türünü eski adıyla da verebiliyor.
private let kEskiHtmlPanoTuru = NSPasteboard.PasteboardType("Apple HTML pasteboard type")

// MARK: - Görsel yapıştırma/sürükleme kabul eden metin görünümü

final class NotMetinGorunumu: NSTextView {

    /// Panodan gelen görseli diske yazıp ek üretmesi için pencereye sorar.
    /// İkinci parametre, görselin eklendiği bölümün başlığı (varsa).
    var gorselEklenecek: ((NSImage, String?) -> ResimEki?)?

    /// Kopyalanan Markdown'ı bu sayfaya uygun biçimde hazırlatır: içindeki
    /// görsellerin dosyaları hedef sayfanın klasörüne kopyalanır.
    /// Parametreler: Markdown metni ve kaynak sayfanın klasörü.
    var icerikEklenecek: ((String, URL?) -> NSAttributedString?)?

    /// Bu sayfanın kendi klasörü — kopyalanan görsel bağlarının çözüleceği taban.
    var sayfaTabanKlasoru: (() -> URL?)?

    /// Açıkken yapıştırılan içerik notun biçimine uydurulmaz, kaynağından
    /// geldiği gibi eklenir. ⇧⌘V bunu tek yapıştırma boyunca açar.
    var hamYapistirmaModu = false
    var blokDuzenleniyor = false
    var sayfaYukleniyor = false {
        didSet { if sayfaYukleniyor { kodDurumunuSifirla(); bekleyenBagBoyamasi = nil } }
    }
    var baglarGuncelleniyor = false
    /// Düzenleme sırasında yazılmayan kutu/komşu boşlukları; `didChangeText` uygular.
    var bekleyenCevreAraligi: NSRange?
    var cevreGorunumuUygulaniyor = false
    let sayfaBulucusu = HizliBulucu()
    var bagTamamlamaAraligi: NSRange?
    var kapatilanBagKonumu: Int?
    let blokMenusu = BlokMenusu()
    let blokTutamaci = BlokTutamaci()
    let secimCubugu = SecimCubugu()
    var slashAraligi: NSRange?
    var kapatilanSlashKonumu: Int?
    var kucukYazi = false
    var yaziOlcegiUygulaniyor = false
    let kelimeMetni = NSMutableString(string: "")
    var kelimeSayisi = 0
    var altBilgiDegisti: (() -> Void)?
    var kodBekleyenAraliklar: [NSRange] = []
    var kodZamanlayicisi: Timer?
    var kodSurumu = 0
    /// Depo düzenlemesi bitince boyanacak sayfa bağı aralığı (bkz. didProcessEditing).
    var bekleyenBagBoyamasi: NSRange?
    /// Bağ özniteliği yeniden yazılınca imlecin kalması gereken konum (bkz. willProcessEditing).
    var bagSonrasiImlec: Int?
    /// Yalnızca NSTextView'in kullanıcı yazımı (shouldChangeText → didChangeText) kayıt üretir;
    /// doğrudan depo düzenlemesi, blok dönüşümü ve undo/redo imleci kendisi belirler.
    var kullaniciYazimi = false
    private var kopyaSahibi: NotPanoSahibi?
    private weak var izlenenKodDeposu: NSTextStorage?
    private weak var izlenenKaydirmaIcerigi: NSClipView?
    let kodAraclari = KodBloguAraclari()
    let katlama = KatlamaDurumu()
    let belgeAdaptoru = MacBelgeAdaptoru()
    /// İmlecin içinde/yanında durduğu sayfa bağı; yalnızca onun "[[ ]]" işaretleri görünür.
    var etkinSayfaBagi: NSRange?

    /// Tablo vurgusunu çerçevede tutan yerleşim yöneticisi belge yüklenmeden takılır;
    /// sonradan değiştirmek bütün metni yeniden yerleştirir (bkz. `NotYerlesimYoneticisi`).
    /// `init(frame:)` de ezilir: yalnızca kap alan başlatıcı ezilirse Swift `init()` ile
    /// `init(frame:)` kısayollarını alt sınıfa devretmez.
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        yerlesimYoneticisiniTak()
    }

    override init(frame frameRect: NSRect, textContainer container: NSTextContainer?) {
        super.init(frame: frameRect, textContainer: container)
        yerlesimYoneticisiniTak()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) desteklenmiyor") }

    private func yerlesimYoneticisiniTak() {
        guard !(layoutManager is NotYerlesimYoneticisi) else { return }
        textContainer?.replaceLayoutManager(NotYerlesimYoneticisi())
    }

    /// Yüzen biçim çubuğu komutu sürerken panel kaldırılmaz; düğmeye basılıyken
    /// `didChangeText()` paneli gizlerse ikinci tıklama düğmeye ulaşmaz, odak da kayar.
    var bicimCubuguKomutuUygulaniyor = false

    /// Kod yazım özniteliklerini anlamsal yazar; görünüm her atamada adaptörden türetilir.
    override var typingAttributes: [NSAttributedString.Key: Any] {
        get { super.typingAttributes }
        set { super.typingAttributes = belgeAdaptoru.gorunumlu(newValue) }
    }

    override func changeFont(_ sender: Any?) {
        guard isEditable, let yonetici = sender as? NSFontManager, let depo = textStorage else { return }
        let secim = selectedRange()
        if secim.length == 0 {
            typingAttributes = belgeAdaptoru.fontuDegistir(yonetici, oznitelikler: typingAttributes)
            return
        }
        let yeni = NSMutableAttributedString(attributedString: depo.attributedSubstring(from: secim))
        yeni.enumerateAttributes(in: NSRange(location: 0, length: yeni.length)) { o, alt, _ in
            yeni.setAttributes(belgeAdaptoru.fontuDegistir(yonetici, oznitelikler: o), range: alt)
        }
        blokDuzenle(secim, yeni: yeni, secim: secim, yazim: typingAttributes)
    }

    override var backgroundColor: NSColor {
        didSet {
            guard backgroundColor != oldValue else { return }
            needsDisplay = true
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let eski = izlenenKaydirmaIcerigi {
            NotificationCenter.default.removeObserver(self, name: NSView.boundsDidChangeNotification, object: eski)
        }
        izlenenKaydirmaIcerigi = window == nil ? nil : enclosingScrollView?.contentView
        if let icerik = izlenenKaydirmaIcerigi {
            icerik.postsBoundsChangedNotifications = true
            NotificationCenter.default.addObserver(self, selector: #selector(kodVeResimAraclariniGuncelle(_:)),
                                                   name: NSView.boundsDidChangeNotification, object: icerik)
        }
        guard let depo = textStorage, izlenenKodDeposu !== depo else { return }
        if let eski = izlenenKodDeposu {
            NotificationCenter.default.removeObserver(self, name: NSTextStorage.didProcessEditingNotification, object: eski)
        }
        izlenenKodDeposu = depo
        layoutManager?.delegate = self
        NotificationCenter.default.addObserver(self, selector: #selector(kodDeposuDegisti(_:)),
                                               name: NSTextStorage.didProcessEditingNotification, object: depo)
        NotificationCenter.default.addObserver(self, selector: #selector(katlamaDeposuDegisti(_:)),
                                               name: NSTextStorage.didProcessEditingNotification, object: depo)
        kodBekleyenAraliklar = [NSRange(location: 0, length: depo.length)]
        kodRenklendirmeyiPlanla()
        addSubview(kodAraclari)
        kodAraclari.isHidden = true
        addSubview(blokTutamaci)
        blokTutamaci.isHidden = true
        kodAraclari.kopyala = { [weak self] in self?.kodBlogunuKopyala() }
    }

    deinit {
        kodZamanlayicisi?.invalidate()
        NotificationCenter.default.removeObserver(self)
    }

    override func keyDown(with event: NSEvent) {
        if isEditable, !hasMarkedText(), [36, 76].contains(event.keyCode),
           event.modifierFlags.intersection([.command, .control, .option, .shift]) == .control,
           kutudanCik() { return }
        if blokTasimaKisayolunuUygula(event) { return }
        if window?.firstResponder === self, katlamaKisayolunuUygula(event) { return }
        secimCubugu.gizle()
        blokTutamaci.isHidden = true
        if sayfaBulucusu.gorunur, !hasMarkedText(), event.modifierFlags.intersection([.command, .control, .option, .shift]).isEmpty {
            switch event.keyCode {
            case 126: sayfaBulucusu.gezin(-1); return
            case 125: sayfaBulucusu.gezin(1); return
            case 36, 76: sayfaBulucusu.sec(); return
            case 53:
                kapatilanBagKonumu = bagTamamlamaAraligi?.location
                bagTamamlamaAraligi = nil
                sayfaBulucusu.gizle()
                return
            default: break
            }
        }
        if blokMenusu.gorunur, !hasMarkedText(),
           event.modifierFlags.intersection(blokMenusu.dilSecimi ? [.command, .control, .option] : [.command, .control, .option, .shift]).isEmpty {
            switch event.keyCode {
            case 126: blokMenusu.gezin(-1); return
            case 125: blokMenusu.gezin(1); return
            case 36, 76:
                if !blokMenusu.dilSecimi, slashKisayolunuUygula() { return }
                blokMenusu.sec(); return
            case 53:
                kapatilanSlashKonumu = slashAraligi?.location
                slashAraligi = nil
                blokMenusu.gizle()
                return
            default:
                if blokMenusu.dilSecimi {
                    blokMenusu.dilSorgusunuYaz(event.characters, sil: event.keyCode == 51)
                    return
                }
            }
        }
        super.keyDown(with: event)
        sayfaBulucusunuGuncelle()
        if !sayfaBulucusu.gorunur { blokMenusunuGuncelle() }
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        (window?.firstResponder === self && katlamaKisayolunuUygula(event)) || super.performKeyEquivalent(with: event)
    }

    override func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(katlamaKomutu(_:)) {
            return isEditable && !katlama.basliklar.isEmpty
        }
        return super.validateMenuItem(menuItem)
    }

    override func setSelectedRanges(_ ranges: [NSValue], affinity: NSSelectionAffinity, stillSelecting flag: Bool) {
        for range in ranges { katliAraligiAc(range.rangeValue) }
        super.setSelectedRanges(ranges, affinity: affinity, stillSelecting: flag)
        etkinSayfaBaginiGuncelle()
        // Sol/Sağ ile kutunun son satır sonunun dışına dönünce AppKit önceki karakterin
        // (kutunun) özniteliklerini taşır; buraya yazım kutu stilini/paragraf boşluğunu
        // devralıp çerçeveyi bozmasın.
        blokYaziminiGuncelle(secimiDuzenle: false)
    }

    override func scrollRangeToVisible(_ range: NSRange) {
        katliAraligiAc(range)
        super.scrollRangeToVisible(range)
    }

    override func shouldChangeText(in affectedCharRange: NSRange, replacementString: String?) -> Bool {
        bagSonrasiImlec = nil
        let izin = super.shouldChangeText(in: affectedCharRange, replacementString: replacementString)
        kullaniciYazimi = izin && !blokDuzenleniyor && undoManager?.isUndoing != true && undoManager?.isRedoing != true
        if izin { blokCerceveleriniKirlet(affectedCharRange) }
        return izin
    }

    override func didChangeText() {
        cevreGorunumunuUygula()
        blokMenusu.gizle()
        if !bicimCubuguKomutuUygulaniyor { secimCubugu.gizle() }
        yazimOlceginiGuncelle()
        let imlec = bagSonrasiImlec
        bagSonrasiImlec = nil
        kullaniciYazimi = false
        // Çoklu seçim veya seçili aralık (Replace-All vb.) varsa seçime dokunulmaz.
        if let imlec, !hasMarkedText(), selectedRanges.count == 1, selectedRange().length == 0,
           imlec <= (textStorage?.length ?? 0) {
            setSelectedRange(NSRange(location: imlec, length: 0))
        }
        super.didChangeText()
        blokCerceveleriniKirlet(selectedRange())
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.kodVeResimAraclariniGuncelle()
            self.sayfaBulucusunuGuncelle()
            if !self.sayfaBulucusu.gorunur { self.blokMenusunuGuncelle() }
        }
    }

    override func resignFirstResponder() -> Bool {
        yuzerGorunumleriGizle()
        return super.resignFirstResponder()
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        yuzerGorunumleriGizle()
        super.viewWillMove(toWindow: newWindow)
    }

    func blokTamamlayicisiniYaz(_ metin: String) {
        blokYaziminiGuncelle()
        super.insertText(metin, replacementRange: selectedRange())
        breakUndoCoalescing()
        // Tamamlayıcı normal yazım geçmişinde kalsın; dönüşüm ayrı bir undo olsun.
        if let yonetici = undoManager, yonetici.groupsByEvent, yonetici.groupingLevel == 1 {
            yonetici.endUndoGrouping()
        }
    }

    override func insertText(_ insertString: Any, replacementRange: NSRange) {
        secimCubugu.gizle()
        sayfaBagYaziminiTemizle()
        var replacementRange = replacementRange
        // Kutunun sınırını aşan seçimin üzerine yazmak, silme gibi kutuyu korumalı.
        if !hasMarkedText(), selectedRange().length > 0,
           replacementRange.location == NSNotFound || replacementRange == selectedRange() {
            _ = cerceveliSecimiSil(yerineYazilacak: true)
            if replacementRange.location != NSNotFound { replacementRange = selectedRange() }
        }
        if let metin = insertString as? String, metin.contains("[") { kapatilanBagKonumu = nil }
        if let metin = insertString as? String, metin.contains("/") { kapatilanSlashKonumu = nil }
        if !hasMarkedText(), let metin = insertString as? String, metin == " ",
           (replacementRange.location == NSNotFound || replacementRange == selectedRange()),
           slashKisayolunuUygula() || blokKisayolunuUygula(metin) { return }
        blokYaziminiGuncelle()
        if let metin = insertString as? String, let eylem = kodEsiEylemi(metin, replacementRange: replacementRange) {
            let secim = selectedRange()
            switch eylem {
            case .atla:
                setSelectedRange(NSRange(location: secim.location + 1, length: 0))
            case .ciftEkle(let cift):
                super.insertText(cift, replacementRange: secim)
                setSelectedRange(NSRange(location: secim.location + 1, length: 0))
            case .sarmala(let acilis, let kapanis):
                let ic = (string as NSString).substring(with: secim)
                super.insertText(acilis + ic + kapanis, replacementRange: secim)
                setSelectedRange(NSRange(location: secim.location + 1, length: secim.length))
            }
            return
        }
        super.insertText(insertString, replacementRange: replacementRange)
    }

    override func insertNewline(_ sender: Any?) {
        katlamaYeniSatirOncesi()
        blokYaziminiGuncelle()
        if !hasMarkedText(), slashKisayolunuUygula() || blokKisayolunuUygula("\n") || bloktaYeniSatir() { return }
        super.insertNewline(sender)
    }

    override func insertTab(_ sender: Any?) {
        if kodKalibiniAc() { return }
        // Satır başındaki "-" ardından Tab, boşlukla aynı: madde (•) olur.
        if !hasMarkedText(), selectedRange().length == 0, let depo = textStorage {
            let bas = paragrafAraligi().location
            if selectedRange().location == bas + 1, depo.mutableString.character(at: bas) == 45,
               blokKisayolunuUygula(" ") { return }
        }
        if hasMarkedText() || !blokGirintisiniDegistir(1) { super.insertTab(sender) }
    }

    override func insertBacktab(_ sender: Any?) {
        if hasMarkedText() || !blokGirintisiniDegistir(-1) { super.insertBacktab(sender) }
    }

    override func deleteBackward(_ sender: Any?) {
        if hasMarkedText() { super.deleteBackward(sender); return }
        if let es = birlikteSilinecekKodEsi() {
            setSelectedRange(es)
            super.deleteBackward(sender)
            return
        }
        if cerceveliSecimiSil() || blokDevamindaGeriSil() || uyariBasindaSil() || kodBloguBasindaSil() || satirBasindaBicimiKaldir()
            || kutuSinirindaSil(ileri: false) { return }
        super.deleteBackward(sender)
    }

    override func deleteForward(_ sender: Any?) {
        if !hasMarkedText(), cerceveliSecimiSil() || kutuSinirindaSil(ileri: true) { return }
        super.deleteForward(sender)
    }

    // Kelime/satır silme kısayolları da satır başında/sonunda komşu satır sonunu siler.
    override func deleteWordBackward(_ sender: Any?) { if !kutuSinirindaSil(ileri: false) { super.deleteWordBackward(sender) } }
    override func deleteToBeginningOfLine(_ sender: Any?) { if !kutuSinirindaSil(ileri: false) { super.deleteToBeginningOfLine(sender) } }
    override func deleteWordForward(_ sender: Any?) { if !kutuSinirindaSil(ileri: true) { super.deleteWordForward(sender) } }
    override func deleteToEndOfParagraph(_ sender: Any?) { if !kutuSinirindaSil(ileri: true) { super.deleteToEndOfParagraph(sender) } }

    override func delete(_ sender: Any?) {
        if !hasMarkedText(), cerceveliSecimiSil() { return }
        super.delete(sender)
    }

    /// Kutunun içinde kalan seçim yalnızca yazıyı siler; kutu boş satırıyla kalır (yazıyı
    /// silmek kutuyu da götürüyordu). Seçim kutunun sınırını aşıyorsa ve dışında yalnızca
    /// görünmez işaret/satır sonu kaldıysa kutu da silinir. İşlem normal tuş/kesme yolunda
    /// yapılır; depo geri çağrısında düzenleme yapılmaz.
    /// `yerineYazilacak`: seçimin yerine metin girecekse kutudan önceki satır korunur; metin koda karışmaz.
    func cerceveliSecimiSil(yerineYazilacak: Bool = false) -> Bool {
        let secim = selectedRange()
        guard isEditable, let depo = textStorage, secim.length > 0, NSMaxRange(secim) <= depo.length else { return false }
        var kapsam = secim
        var islemler: [(NSRange, NSAttributedString)] = [(secim, NSAttributedString())]
        var imlec = secim.location
        var kutuSilindi = false
        var icindeki: NSRange?
        var kesilen: NSRange?
        depo.enumerateAttribute(kBlokKimligiAnahtari, in: secim) { deger, alt, _ in
            guard deger != nil,
                  depo.attribute(kUyariKutusuAnahtari, at: alt.location, effectiveRange: nil) != nil ||
                  depo.attribute(kKodBloguAnahtari, at: alt.location, effectiveRange: nil) != nil else { return }
            var blok = NSRange()
            _ = depo.attribute(kBlokKimligiAnahtari, at: alt.location, longestEffectiveRange: &blok,
                               in: NSRange(location: 0, length: depo.length))
            // Bloğun tamamı (işareti ve son satır sonuyla) seçilmişse kutu da silinir;
            // yalnızca içindeki yazı seçildiyse kutu boş satırıyla korunur.
            if secim != blok, secim.location >= blok.location, NSMaxRange(secim) <= NSMaxRange(blok) { icindeki = blok; return }
            guard let kalanlar = silinenKutununKalanlari(secim, blok: blok, depo: depo) else {
                if secim.location < blok.location { kesilen = blok }
                return
            }
            kutuSilindi = true
            kapsam = NSUnionRange(kapsam, blok)
            for (aralik, metin) in kalanlar where aralik.length > 0 {
                islemler.append((aralik, NSAttributedString(string: metin)))
                if NSMaxRange(aralik) <= secim.location { imlec -= aralik.length - (metin as NSString).length }
            }
        }
        if !kutuSilindi, let blok = icindeki { return kutuIcindekiSecimiDaralt(secim, blok: blok, depo: depo) }
        if let blok = kesilen {
            // Dışarıdan başlayıp kutunun ortasında biten seçim: kalan gövde düz satıra yapışınca
            // işaretini yitirip kayıtta çoğalıyordu. Kutunun işareti kalır, kalan gövde kutu olarak
            // kendi satırında sürer. Satır ortasından başlayan seçimde o satırın sonu da kalır.
            let icBasi = blok.location + blokIsaretiUzunlugu(depo, konum: blok.location)
            let satirBasi = secim.location == 0 || (depo.string as NSString).character(at: secim.location - 1) == 10
            let disSonu = satirBasi && !yerineYazilacak ? blok.location : blok.location - 1
            islemler[0] = (NSRange(location: secim.location, length: max(0, disSonu - secim.location)), NSAttributedString())
            if NSMaxRange(secim) > icBasi {
                islemler.append((NSRange(location: icBasi, length: NSMaxRange(secim) - icBasi), NSAttributedString()))
            }
        }
        guard kutuSilindi || kesilen != nil else { return false }
        let yeni = NSMutableAttributedString(attributedString: depo.attributedSubstring(from: kapsam))
        for (aralik, metin) in islemler.sorted(by: { $0.0.location > $1.0.location }) {
            yeni.replaceCharacters(in: NSRange(location: aralik.location - kapsam.location, length: aralik.length), with: metin)
        }
        blokDuzenle(kapsam, yeni: yeni, secim: NSRange(location: imlec, length: 0), yazim: [:])
        return true
    }

    /// `super.cut` silmeyi `delete(_:)` üzerinden yapar ve oradaki kutu koruması boş kutu bırakır.
    private func seciliAraligiDogrudanSil() {
        let secim = selectedRange()
        guard shouldChangeText(in: secim, replacementString: "") else { return }
        textStorage?.replaceCharacters(in: secim, with: "")
        didChangeText()
        setSelectedRange(NSRange(location: secim.location, length: 0))
    }

    /// Seçim bir uyarı/kod kutusunun tamamını (işaretinden son satır sonuna) kapsıyor mu?
    private func tumKutuSeciliMi() -> Bool {
        let secim = selectedRange()
        guard let depo = textStorage, secim.length > 0, NSMaxRange(secim) <= depo.length else { return false }
        var bulundu = false
        depo.enumerateAttribute(kBlokKimligiAnahtari, in: secim) { deger, alt, durdur in
            guard deger != nil,
                  depo.attribute(kUyariKutusuAnahtari, at: alt.location, effectiveRange: nil) != nil ||
                  depo.attribute(kKodBloguAnahtari, at: alt.location, effectiveRange: nil) != nil else { return }
            var blok = NSRange()
            _ = depo.attribute(kBlokKimligiAnahtari, at: alt.location, longestEffectiveRange: &blok,
                               in: NSRange(location: 0, length: depo.length))
            if NSIntersectionRange(secim, blok) == blok { bulundu = true; durdur.pointee = true }
        }
        return bulundu
    }

    /// Kutunun ilk işareti ve son satır sonu seçimden çıkarılır; kalan yazı normal yolla
    /// silinir. Silinecek yazı kalmadıysa imleç yazının başına konur.
    private func kutuIcindekiSecimiDaralt(_ secim: NSRange, blok: NSRange, depo: NSTextStorage) -> Bool {
        let bas = max(secim.location, blok.location + blokIsaretiUzunlugu(depo, konum: blok.location))
        var son = NSMaxRange(secim)
        if son == NSMaxRange(blok), son > bas, (depo.string as NSString).character(at: son - 1) == 10 { son -= 1 }
        guard son > bas else {
            setSelectedRange(NSRange(location: min(bas, NSMaxRange(blok)), length: 0))
            return true
        }
        setSelectedRange(NSRange(location: bas, length: son - bas))
        return false
    }

    private func silinenKutununKalanlari(_ secim: NSRange, blok: NSRange, depo: NSTextStorage) -> [(NSRange, String)]? {
        let secilen = NSIntersectionRange(secim, blok)
        let araliklar = [NSRange(location: blok.location, length: secilen.location - blok.location),
                        NSRange(location: NSMaxRange(secilen), length: NSMaxRange(blok) - NSMaxRange(secilen))]
        let kalanlar = araliklar.map { ($0, kodBloguGovdesi(depo.attributedSubstring(from: $0))) }
        guard kalanlar.map(\.1).joined().trimmingCharacters(in: .newlines).isEmpty else { return nil }
        return kalanlar
    }

    private var resimIzlemeAlani: NSTrackingArea?
    private weak var uzerindekiResimHucresi: ResimEkiHucresi?
    private var resimTutamaci: ResimTutamaci?

    // MARK: Görsel tutamaçları

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let resimIzlemeAlani { removeTrackingArea(resimIzlemeAlani) }
        let alan = NSTrackingArea(rect: .zero,
                                 options: [.mouseEnteredAndExited, .mouseMoved, .cursorUpdate,
                                           .activeInKeyWindow, .inVisibleRect],
                                 owner: self, userInfo: nil)
        addTrackingArea(alan)
        resimIzlemeAlani = alan
    }

    override func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        katlamaFaresiniGuncelle(convert(event.locationInWindow, from: nil))
        resimImleciniGuncelle(noktada: convert(event.locationInWindow, from: nil), olay: event)
        kodAraclariniGuncelle(noktada: convert(event.locationInWindow, from: nil))
    }

    override func mouseMoved(with event: NSEvent) {
        super.mouseMoved(with: event)
        let nokta = convert(event.locationInWindow, from: nil)
        katlamaFaresiniGuncelle(nokta)
        kodAraclariniGuncelle(noktada: nokta)
        resimTutamaclariniGuncelle(resimHucresiniBul(noktada: nokta)?.hucre)
        resimImleciniGuncelle(noktada: nokta, olay: event)
        blokTutamaciniGuncelle(noktada: nokta)
        // Görselin üstünde yalnızca boyut tutamaçları görünür.
        if uzerindekiResimHucresi != nil { blokTutamaci.isHidden = true }
    }

    override func cursorUpdate(with event: NSEvent) {
        let tutamactaydi = resimTutamaci != nil
        resimImleciniGuncelle(noktada: convert(event.locationInWindow, from: nil), olay: event)
        if resimTutamaci == nil && !tutamactaydi {
            super.cursorUpdate(with: event)
        }
    }

    override func mouseExited(with event: NSEvent) {
        katlamaFaresiniGuncelle(nil)
        kodAraclari.isHidden = true
        blokTutamaci.isHidden = true
        resimTutamaclariniGuncelle(nil)
        resimTutamaci = nil
        super.mouseExited(with: event)
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        blokCizgileriniCiz(dirtyRect)
        katlamaIsaretleriniCiz(dirtyRect)
    }

    @objc private func kodVeResimAraclariniGuncelle(_ bildirim: Notification? = nil) {
        // Kaydırma ve yeniden dizilimde yalnızca önbellekteki hücreyi denetle.
        let nokta = window.flatMap { $0.isKeyWindow ? convert($0.mouseLocationOutsideOfEventStream, from: nil) : nil }
        kodAraclariniGuncelle(noktada: nokta)
        if nokta.flatMap({ resimHucresi(noktada: $0) }) == nil {
            resimTutamaclariniGuncelle(nil)
        }
        // Tekerle kaydırınca fare yerinde kalır ama altındaki blok değişir; tutamaç eski blokta
        // kalıyordu. Sürüklerken (tuş basılı, otomatik kaydırma) tutamaç gizli kalır.
        if NSEvent.pressedMouseButtons == 0, uzerindekiResimHucresi == nil {
            blokTutamaciniGuncelle(noktada: nokta)
        }
    }

    override func drawBackground(in rect: NSRect) {
        super.drawBackground(in: rect)
        uyariKutulariniCiz(rect)
        kodBloklariniCiz(rect)
    }

    /// Metin kabı görünümden dar olduğunda AppKit sağ/sol boşluktaki tıklamayı clip view'a
    /// bırakıyor; görünümün kendi alanındaki tıklamalar satır sonuna/alt boş alana ulaşsın.
    override func hitTest(_ point: NSPoint) -> NSView? {
        guard !isHidden, alphaValue > 0, let superview else { return super.hitTest(point) }
        if let isabet = super.hitTest(point) { return isabet }
        return bounds.contains(convert(point, from: superview)) ? self : nil
    }

    override func mouseDown(with event: NSEvent) {
        let nokta = convert(event.locationInWindow, from: nil)
        if katlamaIsaretiniTikla(nokta) { return }
        if yapilacakKutusunuDegistir(noktada: nokta) { return }
        if let resim = resimHucresi(noktada: nokta),
           resim.hucre.tutamac(noktada: nokta, cerceve: resim.cerceve) != nil,
           resim.hucre.trackMouse(with: event, in: resim.cerceve, of: self, untilMouseUp: true) {
            // Tutamaç tıklaması NSTextView'ın seçim/sürükleme yoluna girmesin.
            if let pencere = window {
                resimImleciniGuncelle(noktada: convert(pencere.mouseLocationOutsideOfEventStream, from: nil),
                                     olay: NSApp.currentEvent ?? event)
            }
            return
        }
        sayfaBulucusu.gizle()
        if sayfaBaginiTikla(noktada: nokta) { return }
        blokMenusu.gizle()
        if event.modifierFlags.contains(.command), let depo = textStorage {
            let konum = characterIndexForInsertion(at: nokta)
            if konum < depo.length, let bag = depo.attribute(kBaglantiAnahtari, at: konum, effectiveRange: nil),
               let url = (bag as? URL) ?? URL(string: String(describing: bag)) {
                if disBaglantiGecerliMi(url) { NSWorkspace.shared.open(url) }
                return
            }
        }
        if sonSatirinAltinaTiklandi(nokta) {
            secimCubugunuGuncelle()
            return
        }
        super.mouseDown(with: event)
        secimCubugunuGuncelle()
    }

    /// Son satırın altındaki boş alana tıklama, altına yazma niyetidir: imleç sona alınır ve
    /// Enter'daki gibi yeni satır açılır. Son satır zaten satır sonuyla bitiyorsa normal tıklama işler.
    func sonSatirinAltinaTiklandi(_ nokta: NSPoint) -> Bool {
        guard isEditable, !hasMarkedText(), let depo = textStorage, depo.length > 0 else { return false }
        guard sonGorunurSatirinAltinda(nokta) else { return false }
        // İmleç son görünür satırın hemen altına konur; sondaki boş satırlar yazının altında kalır.
        window?.makeFirstResponder(self)
        let hedef = sonSatirAltinaTiklamaHedefi(depo)
        setSelectedRange(NSRange(location: hedef, length: 0))
        katlamaYeniSatirOncesi()
        // Satır sonu yok: kutu içindeyse çık, değilse düz paragraf satırı aç (liste/alıntı devamı değil).
        guard depo.mutableString.character(at: depo.length - 1) == 0x0A else {
            if kutudanCik() { return true }
            return sonaDuzSatirSonuEkle()
        }
        // Satır sonu zaten var: yeni satır açılmaz, yoksa tıklama başına satır çoğalır.
        if kutuAltindakiBosSatiraGec() { return true }
        if hedef < depo.length,
           kKutuAnahtarlari.contains(where: { depo.attribute($0, at: hedef, effectiveRange: nil) != nil }) {
            setSelectedRange(NSRange(location: depo.length, length: 0))
        }
        typingAttributes = [:]
        scrollRangeToVisible(selectedRange())
        return true
    }

    /// Son satırın altındaki boş alan mı? Sondaki boş satırlar düz paragrafa aitse tıklanabilir
    /// satırlardır; yalnızca tüm satırların altındaki boşluk "metnin altı" sayılır. Kutu,
    /// başlık, liste gibi yapısal bir bloğun sonundaki boş satır ise tıklama kutudan çıkmalı.
    private func sonGorunurSatirinAltinda(_ nokta: NSPoint) -> Bool {
        guard let duzen = layoutManager, let depo = textStorage, depo.length > 0,
              let kap = textContainer else { return false }
        duzen.ensureLayout(for: kap)
        let son = depo.length - 1
        let yapisal = [kKodBloguAnahtari, kUyariKutusuAnahtari, kMetinBloguAnahtari,
                       kBaslikSeviyesiAnahtari, kBlokIsaretiAnahtari].contains {
            depo.attribute($0, at: son, effectiveRange: nil) != nil
        }
        let alt: CGFloat
        if yapisal {
            let ns = depo.mutableString
            var konum = son
            while konum > 0 {
                let c = ns.character(at: konum)
                if c != 0x0A && c != 0x0D && c != 0x20 && c != 0x09 && c != 0x200B { break }
                konum -= 1
            }
            alt = duzen.lineFragmentRect(forGlyphAt: duzen.glyphIndexForCharacter(at: konum), effectiveRange: nil).maxY
        } else {
            let sonGlif = duzen.glyphIndexForCharacter(at: son)
            let sonSatir = duzen.lineFragmentRect(forGlyphAt: sonGlif, effectiveRange: nil).maxY
            alt = max(sonSatir, duzen.extraLineFragmentRect.maxY)
        }
        return nokta.y > alt + textContainerOrigin.y
    }

    /// Kutuların tamamı ve komşu satırlar düzenleme bittikten sonra, ayrı ve yalnızca öznitelik
    /// değiştiren bir düzenlemeyle güncellenir; imleç yerinde kalır.
    func cevreGorunumunuUygula() {
        guard let aralik = bekleyenCevreAraligi, let depo = textStorage, !sayfaYukleniyor else { bekleyenCevreAraligi = nil; return }
        bekleyenCevreAraligi = nil
        let sinirli = NSIntersectionRange(aralik, NSRange(location: 0, length: depo.length))
        guard depo.length > 0 else { return }
        cevreGorunumuUygulaniyor = true
        defer { cevreGorunumuUygulaniyor = false }
        let secim = selectedRanges
        depo.beginEditing()
        belgeAdaptoru.cevreyiUygula(depo, aralik: sinirli.length > 0 ? sinirli : depo.mutableString.paragraphRange(for: NSRange(location: min(sinirli.location, depo.length - 1), length: 0)))
        depo.endEditing()
        if selectedRanges != secim { selectedRanges = secim }
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        let nokta = convert(event.locationInWindow, from: nil)
        let konum = characterIndexForInsertion(at: nokta)
        // Kutunun öğesi sistem menüsüne eklenir: kes/kopyala/yapıştır her yerde aynı kalır.
        let menu = super.menu(for: event) ?? NSMenu()
        if let depo = textStorage, konum < depo.length {
            let sinirlar = depo.attribute(kKodBloguAnahtari, at: konum, effectiveRange: nil) as? [String: String]
            let uyari = MetinBlogu(oznitelik: depo.attribute(kMetinBloguAnahtari, at: konum, effectiveRange: nil))?.tur == .uyari
            if sinirlar != nil || uyari {
                // Seçimin içine sağ tıklanırsa seçim korunur; hizalama seçili satırlara uygulanır.
                if !(selectedRange().length > 0 && NSLocationInRange(konum, selectedRange())) {
                    setSelectedRange(NSRange(location: konum, length: 0))
                }
                if let sinirlar {
                    menu.insertItem(kodDilOgesi(sinirlar), at: 0)
                } else {
                    let renk = NSMenuItem(title: "Renk", action: nil, keyEquivalent: "")
                    renk.submenu = uyariRenkMenusu()
                    menu.insertItem(renk, at: 0)
                }
            }
        }
        hizalamaOgeleriniEkle(menu)
        return gorunumBaglamMenusunuEkle(menu, hedef: window as? NotPenceresi)
    }

    /// Menünün başına simgeli "Ortala" ve "Sola yasla"; seçimin hizası işaretli.
    private func hizalamaOgeleriniEkle(_ menu: NSMenu) {
        guard let pencere = window as? NotPenceresi, let depo = textStorage else { return }
        var ortali = typingAttributes[kOrtaliAnahtari] as? Bool == true
        if depo.length > 0 {
            let konum = min(selectedRange().location, depo.length - 1)
            if let sinirlar = depo.attribute(kKodBloguAnahtari, at: konum, effectiveRange: nil) as? [String: String] {
                ortali = kodBloguOrtaliMi(sinirlar)
            } else if selectedRange().location < depo.length {
                ortali = depo.attribute(kOrtaliAnahtari, at: konum, effectiveRange: nil) as? Bool == true
            }
        }
        let ogeler: [(String, String, Selector, Bool)] = [
            ("Ortala", "text.aligncenter", #selector(NotPenceresi.ortaliYapKomutu(_:)), ortali),
            ("Sola yasla", "text.alignleft", #selector(NotPenceresi.solaYaslaKomutu(_:)), !ortali)]
        for (sira, (ad, simge, komut, secili)) in ogeler.enumerated() {
            let oge = NSMenuItem(title: ad, action: komut, keyEquivalent: "")
            oge.image = NSImage(systemSymbolName: simge, accessibilityDescription: ad)
            oge.target = pencere
            oge.state = secili ? .on : .off
            menu.insertItem(oge, at: sira)
        }
        menu.insertItem(.separator(), at: ogeler.count)
    }

    private func resimImleciniGuncelle(noktada nokta: NSPoint, olay: NSEvent) {
        let resim = resimHucresi(noktada: nokta)
        let tutulan = resim.flatMap { $0.hucre.tutamac(noktada: nokta, cerceve: $0.cerceve) }
        let degisti = tutulan != resimTutamaci
        resimTutamaci = tutulan
        // NSTextView her fare hareketinde I-beam'e döner; tutamaç üstündeyken yön imleci her
        // harekette yeniden kurulur, yoksa ok bir an görünüp kayboluyordu.
        if let tutulan { tutulan.imlec.set() } else if degisti { super.cursorUpdate(with: olay) }
    }

    func resimTutamaclariniGuncelle(_ hucre: ResimEkiHucresi?) {
        guard uzerindekiResimHucresi !== hucre else { return }
        if let onceki = uzerindekiResimHucresi {
            onceki.tutamaclarGorunur = false
            setNeedsDisplay(onceki.cizimCercevesi)
        }
        uzerindekiResimHucresi = hucre
        if let hucre {
            hucre.tutamaclarGorunur = true
            setNeedsDisplay(hucre.cizimCercevesi)
        }
    }

    private func resimHucresi(noktada nokta: NSPoint) -> (hucre: ResimEkiHucresi, cerceve: NSRect)? {
        guard isEditable, visibleRect.contains(nokta), let hucre = uzerindekiResimHucresi,
              hucre.cizimCercevesi.contains(nokta) else { return nil }
        return (hucre, hucre.cizimCercevesi)
    }

    private func resimHucresiniBul(noktada nokta: NSPoint) -> (hucre: ResimEkiHucresi, cerceve: NSRect)? {
        guard isEditable, visibleRect.contains(nokta), let depo = textStorage,
              let yerlesim = layoutManager, let kapsayici = textContainer else { return nil }
        let gorunen = visibleRect.offsetBy(dx: -textContainerOrigin.x, dy: -textContainerOrigin.y)
        let glifler = yerlesim.glyphRange(forBoundingRect: gorunen, in: kapsayici)
        let karakterler = yerlesim.characterRange(forGlyphRange: glifler, actualGlyphRange: nil)
        var bulunan: (hucre: ResimEkiHucresi, cerceve: NSRect)?
        depo.enumerateAttribute(.attachment, in: karakterler, options: []) { deger, aralik, durdur in
            guard !self.katlama.gizliMi(aralik.location), let ek = deger as? ResimEki, let hucre = ek.attachmentCell as? ResimEkiHucresi,
                  !hucre.cizimCercevesi.isEmpty, hucre.cizimCercevesi.contains(nokta) else { return }
            bulunan = (hucre, hucre.cizimCercevesi)
            durdur.pointee = true
        }
        return bulunan
    }

    override func readSelection(from pboard: NSPasteboard, type: NSPasteboard.PasteboardType) -> Bool {
        // Kutunun sınırını aşan seçim önce silme kuralıyla silinir; yoksa kutu yapısı bozuluyordu.
        if selectedRange().length > 0 { _ = cerceveliSecimiSil(yerineYazilacak: true) }
        blokYaziminiGuncelle()
        if typingAttributes[kKodBloguAnahtari] != nil || typingAttributes[kSatirIciKodAnahtari] != nil {
            // Kodda pano işaretlemesi yorumlanmaz; hedef bloğun kimliği korunur. Notun kendi
            // kopyasında liste/kutu işaretleri ("•\t") görünen yazının parçası değildir, koda girmez.
            guard var metin = kopyalananIcerik(pboard).map({ kodBloguGovdesi($0).replacingOccurrences(of: "\u{FFFC}", with: "") })
                    ?? pboard.string(forType: .string) else {
                // Panoda yalnızca görsel varsa diğer görsel yollarıyla aynı: kutunun altına eklenir.
                guard let gorsel = panodanGorsel(pboard) else { NSSound.beep(); return true }
                gorseliYapistir(gorsel)
                return true
            }
            // Satır sonuna yapıştırılan tam satırın satır sonu, imleçten sonrakiyle çakışıp kodda
            // boş (hayalet) satır bırakıyordu.
            // Satır ortasında/sonunda tam satır kopyası satırı bölmez, alt satıra girer (kutudaki gibi).
            let ns = string as NSString
            if metin.last?.isNewline == true, NSMaxRange(selectedRange()) < ns.length,
               ns.character(at: NSMaxRange(selectedRange())) == 10 {
                metin.removeLast()
                let bas = selectedRange().location
                if bas > 0, ns.character(at: bas - 1) != 10,
                   bas > blokIsaretiUzunlugu(textStorage!, konum: ns.paragraphRange(for: NSRange(location: bas, length: 0)).location)
                       + ns.paragraphRange(for: NSRange(location: bas, length: 0)).location { metin = "\n" + metin }
            }
            icerigiEkle(NSAttributedString(string: metin, attributes: typingAttributes))
            return true
        }
        // ⇧⌘V: kullanıcı bilerek kaynak biçimini istedi.
        if hamYapistirmaModu {
            if let zengin = panodanZenginMetin(pboard) {
                if let icerik = disGorselleriSayfayaAl(zengin) {
                    icerigiEkle(MacBelgeAdaptoru.disIcerigiAnlamsalaCevir(icerik, kaynakBicimi: true), kaynakBiciminiKoru: true)
                }
                return true
            }
            return varsayilanOkuma(pboard, tur: type)
        }
        // Önce kendi tipimiz: görseller ve başlıklar eksiksiz taşınsın.
        if let bilgi = pboard.propertyList(forType: kNotPanoTipi) as? [String: Any], bilgi["markdown"] is String {
            if let icerik = kopyalananIcerik(pboard) { icerigiEkle(icerik) }
            // Hazırlama başarısızsa diğer pano tiplerine geçip bozuk ek yapıştırma.
            return true
        }
        if let zengin = panodanZenginMetin(pboard) {
            // Ekler önce sayfaya yazılır; anlamsal dönüşüm görseli dosya yoluyla taşır.
            if let icerik = disGorselleriSayfayaAl(zengin) { icerigiEkle(disZenginIcerigi(icerik)) }
            return true
        }
        if let gorsel = panodanGorsel(pboard) {
            gorseliYapistir(gorsel)
            return true
        }
        // Başka bir uygulamadan gelen içerik: notun kendi yazım biçimine uydurulur.
        if let icerik = disPanoIcerigi(pboard) {
            icerigiEkle(icerik)
            return true
        }
        return varsayilanOkuma(pboard, tur: type)
    }

    private func gorseliYapistir(_ gorsel: NSImage) {
        if let ek = gorselEklenecek?(gorsel, bulunanBolumBasligi()) { ekiEkle(ek) } else { gorselYapistirmaHatasiniBildir() }
    }

    /// HTML süre sınırına takıldıysa (bkz. `panodanZenginMetin`) AppKit onu süresiz yeniden
    /// indirmesin: düz metin varsa o okunur, yoksa yapıştırma donmak yerine yapılmaz.
    private func varsayilanOkuma(_ pano: NSPasteboard, tur: NSPasteboard.PasteboardType) -> Bool {
        guard tur == .html || tur == kEskiHtmlPanoTuru else { return super.readSelection(from: pano, type: tur) }
        guard pano.string(forType: .string) != nil else { return false }
        return super.readSelection(from: pano, type: .string)
    }

    /// Panodaki içeriği notun biçimine uydurmadan, kaynağındaki hâliyle yapıştırır.
    func hamYapistir() {
        hamYapistirmaModu = true
        defer { hamYapistirmaModu = false }
        pasteAsRichText(nil)
    }

    // MARK: Dış içerik

    /// Dış zengin içeriği notun biçimine çevirir; içindeki tablolar Markdown tablosu olur.
    private func disZenginIcerigi(_ icerik: NSAttributedString) -> NSAttributedString {
        let taban = sayfaTabanKlasoru?() ?? notlarKlasoru()
        let sonuc = NSMutableAttributedString()
        // Tablonun önünde ve arkasında boş satır olur: Obsidian bitişik tabloyu göstermez,
        // tablonun hemen altındaki metin satırı da tabloya satır olarak katılırdı.
        func bosSatirlaAyir() {
            guard sonuc.length > 0 else { return }
            while !sonuc.string.hasSuffix("\n\n") { sonuc.append(NSAttributedString(string: "\n")) }
        }
        var oncekiTablo = false
        for parca in MacBelgeAdaptoru.tablolaraBol(icerik) {
            switch parca {
            case .metin(let metin):
                if oncekiTablo { bosSatirlaAyir() }
                sonuc.append(disIcerigiNotBicimineCevir(MacBelgeAdaptoru.disIcerigiAnlamsalaCevir(metin)))
                oncekiTablo = false
            case .tablo(let markdown):
                bosSatirlaAyir()
                // Hücreler yerel tabloya çizilir; diğer metin gibi seçilir, silinir, düzenlenir.
                sonuc.append(belgeAdaptoru.gorunumluBelge(markdowndenAttributedStringUret(markdown, taban: taban)))
                oncekiTablo = true
            }
        }
        return sonuc
    }

    /// Panodaki düz metni Markdown olarak yorumlayıp notun biçimine çevirir.
    private func disPanoIcerigi(_ pano: NSPasteboard) -> NSAttributedString? {
        guard let metin = pano.string(forType: .string).map(sekmeliMetniTabloyaCevir), !metin.isEmpty else { return nil }
        let taban = sayfaTabanKlasoru?() ?? notlarKlasoru()
        let icerik = MacBelgeAdaptoru.yapistirmaBelgesi(disMetniNotBicimineCevir(metin, taban: taban), taban: taban)
        return icerik.length > 0 ? icerik : nil
    }

    private func panodanZenginMetin(_ pano: NSPasteboard) -> NSAttributedString? {
        if let veri = pano.data(forType: .rtfd),
           let icerik = NSAttributedString(rtfd: veri, documentAttributes: nil) { return icerik }
        if let veri = pano.data(forType: .rtf),
           let icerik = NSAttributedString(rtf: veri, documentAttributes: nil) { return icerik }
        // HTML içe aktarıcı uzak <img> adreslerini ana thread'de indirir; erişilemeyen bir
        // adres yapıştırmayı ~60 sn kilitliyordu. Süre dolunca nil döner ve düz metne düşülür.
        // Süre yalnızca uzak kaynak varken uygulanır: içe aktarıcının ilk açılışı yavaş makinede
        // süreyi aşıyor, uzak kaynaksız tablo da düz metne düşüyordu.
        if let veri = pano.data(forType: .html) {
            var secenekler: [NSAttributedString.DocumentReadingOptionKey: Any] = [
                .documentType: NSAttributedString.DocumentType.html,
                .characterEncoding: String.Encoding.utf8.rawValue]
            if htmlUzakKaynakIceriyor(veri) { secenekler[.timeout] = kHtmlIceAktarmaSuresi }
            if let icerik = try? NSAttributedString(data: veri, options: secenekler, documentAttributes: nil) { return icerik }
        }
        return nil
    }

    /// Dış içerikteki görselleri diske yazıp `ResimEki`ye çevirir.
    ///
    /// Yapıştırılan RTFD/HTML görselleri yalnızca bellekte duruyordu: not
    /// kaydedilince `![](...)` bağı üretilmediği için sessizce kayboluyorlardı.
    func disGorselleriSayfayaAl(_ icerik: NSAttributedString) -> NSAttributedString? {
        let sonuc = NSMutableAttributedString(attributedString: icerik)
        // Ekler önce hazırlanır; başarısızlıkta içeriğin tamamı iptal edilir.
        var yenilenecekler: [(NSRange, ResimEki)] = []
        var basarisiz = false
        sonuc.enumerateAttribute(.attachment, in: NSRange(location: 0, length: sonuc.length), options: []) { deger, aralik, durdur in
            guard let ek = deger as? NSTextAttachment, !(ek is ResimEki) else { return }
            guard let gorsel = ekinGorseli(ek),
                  let yeni = gorselEklenecek?(gorsel, bulunanBolumBasligi()) else {
                basarisiz = true
                durdur.pointee = true
                return
            }
            yenilenecekler.append((aralik, yeni))
        }
        guard !basarisiz else {
            gorselYapistirmaHatasiniBildir()
            return nil
        }
        for (aralik, ek) in yenilenecekler.reversed() {
            sonuc.addAttribute(.attachment, value: ek, range: aralik)
        }
        return sonuc
    }

    private func gorselYapistirmaHatasiniBildir() {
        let uyari = NSAlert()
        uyari.alertStyle = .critical
        uyari.messageText = "Görsel yapıştırılamadı"
        uyari.informativeText = "Görsel okunamadı veya bu sayfanın görsel klasörüne kaydedilemedi. Yapıştırma iptal edildi."
        uyari.addButton(withTitle: "Tamam")
        uyari.runModal()
    }

    private func ekinGorseli(_ ek: NSTextAttachment) -> NSImage? {
        if let gorsel = ek.image, gorsel.size.width > 0 { return gorsel }
        if let hucre = ek.attachmentCell as? NSTextAttachmentCell,
           let gorsel = hucre.image, gorsel.size.width > 0 { return gorsel }
        if let veri = ek.fileWrapper?.regularFileContents,
           let gorsel = NSImage(data: veri), gorsel.size.width > 0 { return gorsel }
        return nil
    }

    // MARK: Kopyalama

    override func copy(_ sender: Any?) {
        super.copy(sender)
        // Markdown üretimi büyük seçimde asıl yüktür ve başka uygulamaya yapıştırmada hiç gerekmez.
        // Seçim şimdi saklanır; panodan istenince çevrilir (sonraki düzenlemeler kopyayı etkilemez).
        guard let depo = textStorage, selectedRange().length > 0, NSMaxRange(selectedRange()) <= depo.length else { return }
        let parca = depo.attributedSubstring(from: selectedRange())
        let kutuIci = secimKutuIcindeMi()
        let sahip = NotPanoSahibi { [weak self] in self?.panoBilgisi(parca, kutuIci: kutuIci) }
        kopyaSahibi = sahip
        NSPasteboard.general.addTypes([kNotPanoTipi], owner: sahip)
    }

    override func cut(_ sender: Any?) {
        // Seçim silinmeden önce okunmalı.
        let bilgi = secimPanoBilgisi()
        super.copy(sender)
        // Silmede kutu yazı kalsın diye korunur; kesilen kutunun yerinde ise boş kutu kalmamalı.
        if tumKutuSeciliMi() { seciliAraligiDogrudanSil(); panoyaYaz(bilgi); return }
        if !cerceveliSecimiSil() { super.cut(sender) }
        panoyaYaz(bilgi)
    }

    private func secimPanoBilgisi() -> [String: Any]? {
        guard let metinDeposu = textStorage else { return nil }
        let aralik = selectedRange()
        guard aralik.length > 0, NSMaxRange(aralik) <= metinDeposu.length else { return nil }
        return panoBilgisi(metinDeposu.attributedSubstring(from: aralik), kutuIci: secimKutuIcindeMi())
    }

    /// Seçim tek bir kod/uyarı kutusunun içinde kalıyor ama kutunun tamamı değil mi?
    private func secimKutuIcindeMi() -> Bool {
        let secim = selectedRange()
        guard let depo = textStorage, secim.length > 0, NSMaxRange(secim) <= depo.length,
              depo.attribute(kKodBloguAnahtari, at: secim.location, effectiveRange: nil) != nil ||
              depo.attribute(kUyariKutusuAnahtari, at: secim.location, effectiveRange: nil) != nil else { return false }
        var blok = NSRange()
        _ = depo.attribute(kBlokKimligiAnahtari, at: secim.location, longestEffectiveRange: &blok,
                           in: NSRange(location: 0, length: depo.length))
        return NSMaxRange(secim) <= NSMaxRange(blok) && secim != blok
    }

    /// Kutunun içinden alınan parça kutusunu taşımaz: boş bir yere yapıştırılınca yine taralı
    /// kutu (ya da satır içi kod) olarak geliyordu. Kod parçası `duz` olarak, olduğu gibi taşınır;
    /// Markdown'a çevrilirse içindeki `**`, `|` gibi işaretler yapıştırılınca biçime dönerdi.
    /// Kutunun tamamı ya da sınırını aşan seçim kutusuyla birlikte kopyalanır.
    private func panoBilgisi(_ secim: NSAttributedString, kutuIci: Bool) -> [String: Any]? {
        let parca = NSMutableAttributedString(attributedString: secim)
        var bilgi: [String: Any] = [:]
        if kutuIci, parca.attribute(kKodBloguAnahtari, at: 0, effectiveRange: nil) != nil {
            bilgi["duz"] = kodBloguGovdesi(parca)
        } else if kutuIci || !parca.string.contains(where: \.isNewline) {
            satirIcineIndir(parca)
        } else {
            uyariDevaminiBasaCevir(parca)
        }
        let markdown = bilgi["duz"] as? String ?? markdownMetniUret(parca)
        guard !markdown.isEmpty else { return nil }
        bilgi["markdown"] = markdown
        if let taban = sayfaTabanKlasoru?() { bilgi["taban"] = taban.path }
        return bilgi
    }

    /// Parça bloğunu taşımaz: kutudan ya da başlıktan seçilen bir kelime yapıştırıldığı satırı
    /// bölüp yeni blok açıyordu.
    private func satirIcineIndir(_ parca: NSMutableAttributedString) {
        let tum = NSRange(location: 0, length: parca.length)
        var isaretler: [NSRange] = []
        parca.enumerateAttribute(kBlokIsaretiAnahtari, in: tum, options: []) { deger, aralik, _ in
            if deger != nil { isaretler.append(aralik) }
        }
        for anahtar in [kMetinBloguAnahtari, kUyariKutusuAnahtari, kBlokKimligiAnahtari, kParagrafGeometrisiAnahtari,
                        kKodBloguAnahtari, kKodBloguDiliAnahtari, kMarkdownKaynakAnahtari, kBosKodSatiriAnahtari,
                        kBaslikSeviyesiAnahtari, kOrtaliAnahtari, kTabloHucresiAnahtari, kTabloSatiriAnahtari, kTabloGorselAnahtari,
                        kTabloModeliAnahtari, .paragraphStyle] {
            parca.removeAttribute(anahtar, range: tum)
        }
        for aralik in isaretler.reversed() { parca.deleteCharacters(in: aralik) }
    }

    func panoyaYaz(_ bilgi: [String: Any]?) {
        guard let bilgi else { return }
        let pano = NSPasteboard.general
        pano.addTypes([kNotPanoTipi], owner: nil)
        pano.setPropertyList(bilgi, forType: kNotPanoTipi)
    }

    /// Panoda kendi tipimiz varsa görselleri bu sayfaya kopyalanmış içeriği döner.
    private func kopyalananIcerik(_ pano: NSPasteboard) -> NSAttributedString? {
        guard let bilgi = pano.propertyList(forType: kNotPanoTipi) as? [String: Any],
              let markdown = bilgi["markdown"] as? String else { return nil }
        if let duz = bilgi["duz"] as? String { return NSAttributedString(string: duz) }
        let taban = (bilgi["taban"] as? String).map { URL(fileURLWithPath: $0) }
        return icerikEklenecek?(markdown, taban)
    }

    func icerigiEkle(_ icerik: NSAttributedString, kaynakBiciminiKoru: Bool = false) {
        let kodda = typingAttributes[kKodBloguAnahtari] != nil || typingAttributes[kSatirIciKodAnahtari] != nil
        // Görünmez blok işaretleri (U+200B) kodda metne karışıp kayda sızıyordu.
        let icerik = kodda ? NSMutableAttributedString(string: icerik.string.replacingOccurrences(of: "\u{200B}", with: ""),
                                                       attributes: typingAttributes)
            : NSMutableAttributedString(attributedString: icerik)
        if !kodda { ciplakBaglariIsaretle(icerik, aralik: NSRange(location: 0, length: icerik.length)) }
        var aralik = selectedRange()
        var kutuya = false
        if !kodda, let depo = textStorage, let kutu = blok(paragrafAraligi()), kutu.tur == .uyari,
           aralik.length == 0 || depo.attribute(kUyariKutusuAnahtari, at: NSMaxRange(aralik) - 1, effectiveRange: nil)
               as? String == kutu.uyariKimligi {
            // Kutunun işareti yerinde kalır; seçim işaretten başlasa da metin işaretten sonra girer.
            let paragraf = depo.mutableString.paragraphRange(for: NSRange(location: aralik.location, length: 0))
            let isaretSonu = paragraf.location + blokIsaretiUzunlugu(depo, konum: paragraf.location)
            if aralik.location < isaretSonu {
                aralik = NSRange(location: isaretSonu, length: max(0, NSMaxRange(aralik) - isaretSonu))
            }
            let ns = depo.mutableString
            kutuyaKat(icerik, kutu: kutu, satirBasinda: aralik.location == isaretSonu,
                      ardindanSatirSonu: NSMaxRange(aralik) >= ns.length || ns.character(at: NSMaxRange(aralik)) == 10)
            kutuya = true
        }
        if !kodda, !kutuya, icerik.length > 0, let depo = textStorage {
            let ns = depo.mutableString
            // İmleç satırın blok işaretinden hemen sonraysa satır başındadır: blok içerik işaretin
            // ortasına değil satırın önüne girer (işaret yerinde kalmazsa satır bloğunu yitirirdi).
            // Satır boşsa (yeni açılmış kutu) içerik o satırın yerine geçer.
            if aralik.length == 0, aralik.location > 0, aralik.location <= ns.length,
               icerik.attribute(kBlokIsaretiAnahtari, at: 0, effectiveRange: nil) != nil {
                let paragraf = ns.paragraphRange(for: NSRange(location: aralik.location - 1, length: 0))
                let isaret = blokIsaretiUzunlugu(depo, konum: paragraf.location)
                if isaret > 0, aralik.location == paragraf.location + isaret {
                    let sonu = ns.substring(with: paragraf).hasSuffix("\n") ? 1 : 0
                    aralik = NSRange(location: paragraf.location,
                                     length: paragraf.length - isaret <= sonu ? paragraf.length - sonu : 0)
                    if aralik.length > 0, NSMaxRange(aralik) < ns.length, icerik.string.hasSuffix("\n"),
                       icerik.attribute(kKodBloguAnahtari, at: icerik.length - 1, effectiveRange: nil) == nil {
                        icerik.deleteCharacters(in: NSRange(location: icerik.length - 1, length: 1))
                    }
                }
            }
            // Blok işaretiyle başlayan içerik (kod, uyarı, liste, alıntı) satır ortasına yapışırsa
            // işareti metne karışır ve blok bozulur; yeni satırdan başlamalı.
            if icerik.attribute(kBlokIsaretiAnahtari, at: 0, effectiveRange: nil) != nil,
               aralik.location > 0, ns.character(at: aralik.location - 1) != 10,
               aralik.length == 0, aralik.location < ns.length, ns.character(at: aralik.location) == 10,
               icerik.string.hasSuffix("\n"),
               icerik.attribute(kKodBloguAnahtari, at: icerik.length - 1, effectiveRange: nil) != nil {
                // Kodun son satır sonu kapanış çitini taşır, silinemez; satır sonundaki imlecin
                // ardındaki satır sonuyla çakışıp altta boş satır bırakmasın diye alt satıra girer.
                aralik.location += 1
            } else if icerik.attribute(kBlokIsaretiAnahtari, at: 0, effectiveRange: nil) != nil,
               aralik.location > 0, ns.character(at: aralik.location - 1) != 10 {
                icerik.insert(NSAttributedString(string: "\n"), at: 0)
                // Satır sonuna yapıştırılan tam satırların kapanış satır sonu, imleçten sonraki
                // satır sonuyla çakışır; kalırsa kutunun içinde boş (hayalet) satır doğuyordu.
                if NSMaxRange(aralik) < ns.length, ns.character(at: NSMaxRange(aralik)) == 10,
                   icerik.string.hasSuffix("\n"),
                   icerik.attribute(kKodBloguAnahtari, at: icerik.length - 1, effectiveRange: nil) == nil {
                    icerik.deleteCharacters(in: NSRange(location: icerik.length - 1, length: 1))
                }
            }
            // Son satırı blok olan içerik, imleçten sonraki metni kendi bloğuna katmamalı.
            if NSMaxRange(aralik) < ns.length, ns.character(at: NSMaxRange(aralik)) != 10,
               !icerik.string.hasSuffix("\n"),
               icerik.attribute(kMetinBloguAnahtari, at: icerik.length - 1, effectiveRange: nil) != nil,
               icerik.attribute(kKodBloguAnahtari, at: icerik.length - 1, effectiveRange: nil) == nil {
                icerik.append(NSAttributedString(string: "\n"))
            }
            if NSMaxRange(aralik) < ns.length, ns.character(at: NSMaxRange(aralik)) != 10 {
                var sonBlok = NSRange()
                if var sinirlar = icerik.attribute(kKodBloguAnahtari, at: icerik.length - 1,
                       longestEffectiveRange: &sonBlok, in: NSRange(location: 0, length: icerik.length)) as? [String: String] {
                    // Yapıştırılan çit, arkasındaki gövde metnini kodun içine almamalı.
                    if (sinirlar["kapanis"] ?? "").isEmpty {
                        sinirlar["kapanis"] = String((sinirlar["acilis"] ?? "```").prefix { $0 == "`" })
                    }
                    if sinirlar["kapanis"]?.hasSuffix("\n") != true { sinirlar["kapanis", default: "```"] += "\n" }
                    icerik.addAttribute(kKodBloguAnahtari, value: sinirlar, range: sonBlok)
                    if !icerik.string.hasSuffix("\n") {
                        icerik.append(NSAttributedString(string: "\n", attributes: kodBloguOznitelikleri(sinirlar)))
                    }
                }
            }
        }
        guard shouldChangeText(in: aralik, replacementString: icerik.string) else { return }
        textStorage?.beginEditing()
        textStorage?.replaceCharacters(in: aralik, with: icerik)
        textStorage?.endEditing()
        didChangeText()
        setSelectedRange(NSRange(location: aralik.location + icerik.length, length: 0))
        if !kaynakBiciminiKoru, !kodda { typingAttributes = [:] }
    }

    /// İmlecin bulunduğu yerden yukarı doğru en yakın başlık satırının metni.
    /// Görsel dosyasını o bölümün adıyla kaydetmek için kullanılır.
    private func bulunanBolumBasligi() -> String? {
        guard let metinDeposu = textStorage, metinDeposu.length > 0 else { return nil }
        let ns = metinDeposu.string as NSString
        var aralik = ns.paragraphRange(for: NSRange(location: min(selectedRange().location, ns.length - 1), length: 0))
        while true {
            if aralik.length > 0,
               metinDeposu.attribute(kBaslikSeviyesiAnahtari, at: aralik.location, effectiveRange: nil) != nil {
                let baslik = ns.substring(with: aralik).trimmingCharacters(in: .whitespacesAndNewlines)
                if !baslik.isEmpty { return baslik }
            }
            guard aralik.location > 0 else { return nil }
            aralik = ns.paragraphRange(for: NSRange(location: aralik.location - 1, length: 0))
        }
    }

    private func panodanGorsel(_ pano: NSPasteboard) -> NSImage? {
        // Ekran görüntüleri ve kopyalanan görseller doğrudan pano verisi olarak gelir.
        if let gorsel = NSImage(pasteboard: pano), gorsel.size.width > 0 { return gorsel }
        // Finder'dan sürüklenen dosyalar.
        if let urller = pano.readObjects(forClasses: [NSURL.self], options: nil) as? [URL],
           let ilk = urller.first,
           ["png", "jpg", "jpeg", "gif", "heic", "tiff"].contains(ilk.pathExtension.lowercased()) {
            return NSImage(contentsOf: ilk)
        }
        return nil
    }

    func ekiEkle(_ ek: ResimEki) {
        blokYaziminiGuncelle()
        // Markdown kod çiti görsel taşıyamaz (içine yazılan `![]()` yeniden açılınca düz metindir).
        // Araya girince kutu parçalanıyor, kayıt bozuluyordu; görsel kutunun altına gider.
        // Uyarı kutusu aynı yolu izler: işaretsiz görsel satırı onu da ikiye bölüyordu.
        if typingAttributes[kKodBloguAnahtari] != nil || blok(paragrafAraligi())?.tur == .uyari {
            setSelectedRange(NSRange(location: selectedRange().location, length: 0))
            guard kutudanCik() else { return }
        }
        let aralik = selectedRange()
        let ns = (textStorage?.string ?? "") as NSString

        // Görsel kendi satırında (blok) dursun: aynı satırı yazıyla paylaşınca
        // satır yüksekliği görsel kadar olur ve yanında kocaman boşluk oluşur.
        let satirBasindaMi = aralik.location == 0 || ns.character(at: aralik.location - 1) == 10  // "\n"
        let satirSonundaMi = NSMaxRange(aralik) >= ns.length || ns.character(at: NSMaxRange(aralik)) == 10

        // Görsel ve çevresindeki satır sonları normal metin biçiminde olsun (başlık değil).
        let eklenecek = NSMutableAttributedString()
        if !satirBasindaMi { eklenecek.append(NSAttributedString(string: "\n")) }
        let gorselAralikBasi = eklenecek.length
        var gorselOznitelikleri: [NSAttributedString.Key: Any] = [.attachment: ek]
        gorselOznitelikleri[kGorselAnahtari] = MacBelgeAdaptoru.gorselAnlamsali(ek)
        eklenecek.append(NSAttributedString(string: "\u{FFFC}", attributes: gorselOznitelikleri))
        if !satirSonundaMi { eklenecek.append(NSAttributedString(string: "\n")) }

        guard shouldChangeText(in: aralik, replacementString: eklenecek.string) else { return }
        textStorage?.beginEditing()
        textStorage?.replaceCharacters(in: aralik, with: eklenecek)
        textStorage?.endEditing()
        didChangeText()
        // İmleci görselden hemen sonraya al ve yazımın normal biçimde sürmesini sağla.
        setSelectedRange(NSRange(location: aralik.location + gorselAralikBasi + 1, length: 0))
        typingAttributes = [:]
    }
}
