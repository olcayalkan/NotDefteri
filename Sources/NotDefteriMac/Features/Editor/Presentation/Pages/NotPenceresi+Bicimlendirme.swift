import AppKit
import NotDefteriCekirdek

// MARK: - NotPenceresi: Kalın, punto, tema

extension NotPenceresi {

    enum SatirIciBicim { case kalin, italik, ustuCizili, kod, vurgu }

    @objc func kalinKomutu(_ sender: Any?) { satirIciBicimiDegistir(.kalin) }
    @objc func italikKomutu(_ sender: Any?) { satirIciBicimiDegistir(.italik) }
    @objc func ustuCiziliKomutu(_ sender: Any?) { satirIciBicimiDegistir(.ustuCizili) }
    @objc func satirIciKodKomutu(_ sender: Any?) { satirIciBicimiDegistir(.kod) }
    @objc func vurguKomutu(_ sender: Any?) { satirIciBicimiDegistir(.vurgu) }

    private func satirIciBicimiDegistir(_ bicim: SatirIciBicim) {
        guard let depo = metinGorunumu.textStorage else { return }
        metinGorunumu.bicimCubuguKomutuUygulaniyor = true
        defer { metinGorunumu.bicimCubuguKomutuUygulaniyor = false }
        let secim = metinGorunumu.selectedRange()
        // Biçim yalnızca anlamsal anahtara yazılır; font ve renk adaptörde türetilir.
        let anahtar: NSAttributedString.Key
        switch bicim {
        case .kalin: anahtar = kKalinAnahtari
        case .italik: anahtar = kItalikAnahtari
        case .ustuCizili: anahtar = kUstuCiziliAnahtari
        case .kod: anahtar = kSatirIciKodAnahtari
        case .vurgu: anahtar = kVurguAnahtari
        }
        func etkin(_ oznitelikler: [NSAttributedString.Key: Any]) -> Bool {
            bicim == .kalin ? metinGorunumu.belgeAdaptoru.kalinMi(oznitelikler) : oznitelikler[anahtar] as? Bool == true
        }
        func degistir(_ eski: [NSAttributedString.Key: Any], ac: Bool) -> [NSAttributedString.Key: Any] {
            metinGorunumu.belgeAdaptoru.bicimiYaz(anahtar, etkin: ac, oznitelikler: eski)
        }
        if secim.length == 0 {
            metinGorunumu.typingAttributes = degistir(metinGorunumu.typingAttributes, ac: !etkin(metinGorunumu.typingAttributes))
            return
        }
        var parcalar: [SatirIciBicimParcasi] = []
        depo.enumerateAttributes(in: secim) { oznitelikler, _, _ in
            parcalar.append(SatirIciBicimParcasi(
                etkin: etkin(oznitelikler),
                blokIsaretiMi: oznitelikler[kBlokIsaretiAnahtari] as? Bool == true,
                ekMi: oznitelikler[.attachment] != nil))
        }
        let tumuEtkin = satirIciBicimTumuEtkin(parcalar: parcalar)
        let yeni = NSMutableAttributedString(attributedString: depo.attributedSubstring(from: secim))
        yeni.enumerateAttributes(in: NSRange(location: 0, length: yeni.length)) { oznitelikler, alt, _ in
            if oznitelikler[kBlokIsaretiAnahtari] as? Bool != true, oznitelikler[.attachment] == nil {
                yeni.setAttributes(degistir(oznitelikler, ac: !tumuEtkin), range: alt)
            }
        }
        metinGorunumu.blokDuzenle(secim, yeni: yeni, secim: secim, yazim: metinGorunumu.typingAttributes)
        // Çubuk düğmesi tıklanınca odak panelde kalabiliyor; geri alma ve çubuk editöre gitsin.
        makeFirstResponder(metinGorunumu)
        metinGorunumu.secimCubugunuGuncelle()
    }

    /// ⌘O: Word'deki gibi seçili satırları ortalar; hepsi ortalıysa sola döndürür.
    @objc func ortalaKomutu(_ sender: Any?) { hizala(ortali: nil) }
    /// Sağ tık menüsü: aç/kapa değil, istenen hizayı uygular.
    @objc func ortaliYapKomutu(_ sender: Any?) { hizala(ortali: true) }
    @objc func solaYaslaKomutu(_ sender: Any?) { hizala(ortali: false) }

    /// `ortali` nil ise aç/kapa. Kutu, liste, alıntı ve düz satırlar satır satır hizalanır.
    /// Kod satırına `<center>` yazılamaz (kodun parçası olurdu); kod bloğu bütün olarak açılış
    /// çitindeki `{center}` ile hizalanır. Tablo hücreleri atlanır.
    func hizala(ortali istenen: Bool?) {
        guard let depo = metinGorunumu.textStorage else { return }
        let ns = depo.string as NSString
        let tumu = NSRange(location: 0, length: depo.length)
        let secim = metinGorunumu.selectedRange()
        var kapsam = ns.paragraphRange(for: secim)
        var satirlar: [NSRange] = []
        var kodlar: [NSRange] = []
        var konum = kapsam.location
        while konum < NSMaxRange(kapsam) {
            let paragraf = ns.paragraphRange(for: NSRange(location: konum, length: 0))
            var kod = NSRange()
            if depo.attribute(kKodBloguAnahtari, at: paragraf.location, longestEffectiveRange: &kod, in: tumu) != nil {
                if kodlar.last != kod { kodlar.append(kod) }
            } else if depo.attribute(kTabloHucresiAnahtari, at: paragraf.location, effectiveRange: nil) == nil {
                satirlar.append(paragraf)
            }
            konum = NSMaxRange(paragraf)
        }
        for kod in kodlar { kapsam = NSUnionRange(kapsam, kod) }
        var yazim = metinGorunumu.typingAttributes
        // Belge sonundaki boş satırda paragraf yoktur; yalnızca yazılacak metin hizalanır.
        guard !satirlar.isEmpty || !kodlar.isEmpty else {
            guard kapsam.length == 0, yazim[kKodBloguAnahtari] == nil, yazim[kTabloHucresiAnahtari] == nil else { NSSound.beep(); return }
            yazim[kOrtaliAnahtari] = (istenen ?? (yazim[kOrtaliAnahtari] as? Bool != true)) ? true : nil
            metinGorunumu.typingAttributes = metinGorunumu.belgeAdaptoru.gorunumlu(yazim)
            return
        }
        func ortaliMi(_ konum: Int) -> Bool {
            if let sinirlar = depo.attribute(kKodBloguAnahtari, at: konum, effectiveRange: nil) as? [String: String] {
                return kodBloguOrtaliMi(sinirlar)
            }
            return depo.attribute(kOrtaliAnahtari, at: konum, effectiveRange: nil) as? Bool == true
        }
        let ac = istenen ?? !(satirlar + kodlar).allSatisfy { ortaliMi($0.location) }
        let yeni = NSMutableAttributedString(attributedString: depo.attributedSubstring(from: kapsam))
        for satir in satirlar {
            let yerel = NSRange(location: satir.location - kapsam.location, length: satir.length)
            if ac { yeni.addAttribute(kOrtaliAnahtari, value: true, range: yerel) }
            else { yeni.removeAttribute(kOrtaliAnahtari, range: yerel) }
        }
        var kimlikler: Set<String> = []
        for kod in kodlar {
            let yerel = NSRange(location: kod.location - kapsam.location, length: kod.length)
            guard let sinirlar = yeni.attribute(kKodBloguAnahtari, at: yerel.location, effectiveRange: nil) as? [String: String] else { continue }
            yeni.addAttribute(kKodBloguAnahtari, value: kodBloguOrtalanmis(sinirlar, ortali: ac), range: yerel)
            kimlikler.insert(sinirlar["kimlik"] ?? "")
        }
        // Yazım özniteliği eski sınırları taşırsa yeni yazılan karakter kodu ikiye bölerdi.
        if let sinirlar = yazim[kKodBloguAnahtari] as? [String: String] {
            if kimlikler.contains(sinirlar["kimlik"] ?? "") { yazim[kKodBloguAnahtari] = kodBloguOrtalanmis(sinirlar, ortali: ac) }
        } else if yazim[kTabloHucresiAnahtari] == nil {
            yazim[kOrtaliAnahtari] = ac ? true : nil
        }
        metinGorunumu.blokDuzenle(kapsam, yeni: yeni, secim: secim, yazim: metinGorunumu.belgeAdaptoru.gorunumlu(yazim))
    }

    @objc func baglantiKomutu(_ sender: Any?) {
        metinGorunumu.blokYaziminiGuncelle()
        let secim = metinGorunumu.selectedRange()
        let uyari = NSAlert()
        uyari.messageText = "Bağlantı"
        uyari.informativeText = "URL girin. Boş bırakırsanız bağlantı kaldırılır."
        uyari.addButton(withTitle: "Uygula")
        uyari.addButton(withTitle: "Vazgeç")
        let giris = NSTextField(frame: NSRect(x: 0, y: 0, width: 320, height: 24))
        giris.placeholderString = "https://…"
        if let depo = metinGorunumu.textStorage, secim.location < depo.length,
           let url = depo.attribute(kBaglantiAnahtari, at: secim.location, effectiveRange: nil) {
            giris.stringValue = String(describing: url)
        }
        uyari.accessoryView = giris
        uyari.window.initialFirstResponder = giris
        metinGorunumu.yuzerGorunumleriGizle()
        guard uyari.runModal() == .alertFirstButtonReturn else { return }
        let metin = giris.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let url = URL(string: metin)
        guard metin.isEmpty || url.map(disBaglantiGecerliMi) == true else { NSSound.beep(); return }
        guard let depo = metinGorunumu.textStorage, NSMaxRange(secim) <= depo.length else { return }
        let yeni = secim.length > 0
            ? NSMutableAttributedString(attributedString: depo.attributedSubstring(from: secim))
            : NSMutableAttributedString(string: metin, attributes: metinGorunumu.typingAttributes)
        let tumu = NSRange(location: 0, length: yeni.length)
        yeni.removeAttribute(kCiplakBagAnahtari, range: tumu)
        if let url, !metin.isEmpty { yeni.addAttribute(kBaglantiAnahtari, value: url, range: tumu) }
        else { yeni.removeAttribute(kBaglantiAnahtari, range: tumu) }
        metinGorunumu.blokDuzenle(secim, yeni: yeni,
                                  secim: NSRange(location: secim.location, length: yeni.length),
                                  yazim: metinGorunumu.typingAttributes)
        makeFirstResponder(metinGorunumu)
        metinGorunumu.secimCubugunuGuncelle()
    }

    // MARK: Punto (Cmd+* büyüt / Cmd+- küçült)

    @objc func yaziBuyutKomutu(_ sender: Any?) { yaziBoyutunuDegistir(fark: 1) }
    @objc func yaziKucultKomutu(_ sender: Any?) { yaziBoyutunuDegistir(fark: -1) }

    /// Seçili metnin puntosunu değiştirir. Seçim yoksa, bundan sonra yazılacak
    /// metnin (ve varsayılan) puntosu değişir.
    func yaziBoyutunuDegistir(fark: CGFloat) {
        guard let textStorage = metinGorunumu.textStorage else { return }
        let secilen = metinGorunumu.selectedRange()
        let adaptor = metinGorunumu.belgeAdaptoru
        // Gövde puntosu anlamsala, başlığın geçici puntosu görünüm katmanına yazılır.
        func puntoyuYaz(_ oznitelikler: inout [NSAttributedString.Key: Any]) -> Bool {
            let eski = adaptor.punto(oznitelikler)
            let yeni = boyutSinirla(eski + fark)
            guard yeni != eski else { return false }
            adaptor.puntoyuYaz(yeni, oznitelikler: &oznitelikler)
            return true
        }

        if secilen.length == 0 {
            var oznitelikler = metinGorunumu.typingAttributes
            guard puntoyuYaz(&oznitelikler) else { return }
            metinGorunumu.typingAttributes = oznitelikler
            // Yalnızca imlecin o anki yazım puntosu; kalıcı DEĞİL (kayma olmasın).
            gYaziBoyutu = adaptor.punto(oznitelikler)
            puntoGostergesiniGuncelle()
            return
        }

        let yeni = NSMutableAttributedString(attributedString: textStorage.attributedSubstring(from: secilen))
        var degisti = false
        yeni.enumerateAttributes(in: NSRange(location: 0, length: yeni.length)) { oznitelikler, altAralik, _ in
            var o = oznitelikler
            if puntoyuYaz(&o) { yeni.setAttributes(o, range: altAralik); degisti = true }
        }
        guard degisti else { return }
        metinGorunumu.blokDuzenle(secilen, yeni: yeni, secim: secilen, yazim: metinGorunumu.typingAttributes)
        metinGorunumu.undoManager?.setActionName("Yazı Boyutu")
        puntoGostergesiniGuncelle()
    }

    /// İmlecin/seçimin bulunduğu yerin puntosunu kenar paneldeki göstergeye yazar.
    func puntoGostergesiniGuncelle() {
        kenarPaneli.puntoyuGoster(mevcutPunto())
    }

    private func mevcutPunto() -> CGFloat {
        let secilen = metinGorunumu.selectedRange()
        if secilen.length > 0, let textStorage = metinGorunumu.textStorage, secilen.location < textStorage.length {
            return metinGorunumu.belgeAdaptoru.punto(textStorage.attributes(at: secilen.location, effectiveRange: nil))
        }
        return metinGorunumu.belgeAdaptoru.punto(metinGorunumu.typingAttributes)
    }

    func textViewDidChangeSelection(_ notification: Notification) {
        metinGorunumu.secimCubugunuGuncelle()
        puntoGostergesiniGuncelle()
        icindekiler.etkinBasligiGuncelle(imlecKonumu: metinGorunumu.selectedRange().location)
    }

    /// Kaydırırken etkin başlık imleci değil okunan bölümü izler: görünür alanın üst çeyreğindeki
    /// satırın başlığı. Sona gelindiyse son satır alınır ki son bölümün başlığı da etkin olabilsin.
    @objc func editorKaydirildi(_ bildirim: Notification) {
        guard let yerlesim = metinGorunumu.layoutManager, let kap = metinGorunumu.textContainer else { return }
        let gorunur = metinGorunumu.visibleRect
        let sonda = gorunur.maxY >= metinGorunumu.bounds.maxY - 1
        let y = sonda ? gorunur.maxY - 1 : gorunur.minY + min(80, gorunur.height * 0.25)
        // Noktadan dizin sorguları (characterIndex/glyphIndex(for:)) satırdaki glifleri tek tek
        // ölçüyor, kaydırmanın %80'i oradaydı. Yalnızca hangi satırda olduğumuz gerekiyor:
        // ince bir şeridin kestiği glif aralığı satır ağacından gelir. Bildirim çizimden önce
        // geldiği için yerleşimi gerekirse bu sorgu yaptırır (nasılsa hemen çizilecek alan).
        let serit = NSRect(x: 0, y: y - metinGorunumu.textContainerOrigin.y, width: kap.size.width, height: 1)
        let glifler = yerlesim.glyphRange(forBoundingRect: serit, in: kap)
        // Paragraf aralığına denk gelen şerit glif kesmez; etkin başlık bir sonraki adıma kalır.
        guard glifler.length > 0 else { return }
        icindekiler.etkinBasligiGuncelle(imlecKonumu: yerlesim.characterIndexForGlyph(at: glifler.location))
    }

    // MARK: Tema (Görünüm menüsü)

    @objc func temaSecKomutu(_ sender: NSMenuItem) {
        guard let index = sender.representedObject as? Int, temaListesi.indices.contains(index) else { return }
        gTemaIndex = index
        gAyarlar.set(index, forKey: "temaIndex")
        // Sağ tık Görünüm menüsünde temalar diğer görünüm komutlarıyla aynı listede durur.
        for oge in sender.menu?.items ?? [] where oge.action == #selector(temaSecKomutu(_:)) {
            oge.state = (oge.representedObject as? Int) == index ? .on : .off
        }
        if let anaTema = NSApp.mainMenu?.item(withTitle: "Görünüm")?.submenu?.item(withTitle: "Tema")?.submenu {
            for oge in anaTema.items {
                oge.state = (oge.representedObject as? Int) == index ? .on : .off
            }
        }
        temaGorunumunuUygula()
        temaUygulaTumUI()
        NotificationCenter.default.post(name: .notDefteriTemaDegisti, object: self)
    }

    func temaUygulaTumUI() {
        backgroundColor = aktifTema.arkaplan
        icerikGorunum.layer?.backgroundColor = aktifTema.arkaplan.cgColor
        metinGorunumu.backgroundColor = aktifTema.arkaplan
        metinGorunumu.insertionPointColor = kMetinRenk
        metinGorunumu.linkTextAttributes = bagOznitelikleri()
        metinGorunumu.belgeGorunumunuYenile()
        metinGorunumu.sayfaBaglariniBoya()
        baslikCubugu.temayiUygula()
        kenarPaneli.temayiUygula()
        anaSayfa.temayiUygula()
        icindekiler.temayiUygula()
        sayfaDosyalariAlani.temayiUygula()
        sayfaAltBilgisi.textColor = kMetinRenk.withAlphaComponent(0.6)
        metinGorunumu.blokMenusunuGuncelle()
        metinGorunumu.secimCubugunuGuncelle()
    }
}
