import AppKit
import NotDefteriCekirdek

extension NotMetinGorunumu: NSTextStorageDelegate {
    func textStorage(_ textStorage: NSTextStorage, willProcessEditing editedMask: NSTextStorageEditActions,
                     range editedRange: NSRange, changeInLength delta: Int) {
        guard !yaziOlcegiUygulaniyor, !baglarGuncelleniyor, !cevreGorunumuUygulaniyor else { return }
        if !sayfaYukleniyor, !baglarGuncelleniyor, !yaziOlcegiUygulaniyor {
            kelimeSayisiniGuncelle(textStorage, aralik: editedRange, fark: delta)
        }
        // Her düzenlemede görünüm anlamsaldan türetilir. Uyarı sınırı komşu paragrafı da
        // değiştirebildiği için bir sonraki paragraf da kapsanır. Sayfa yüklenirken belge
        // zaten editörün ölçeğiyle görünümlü gelir (bkz. markdownuAc(olcek:)).
        if !yaziOlcegiUygulaniyor, !sayfaYukleniyor, textStorage.length > 0 {
            let ns = textStorage.mutableString
            var paragraf = ns.paragraphRange(for: NSIntersectionRange(editedRange, NSRange(location: 0, length: ns.length)))
            if NSMaxRange(paragraf) < ns.length {
                paragraf = NSUnionRange(paragraf, ns.paragraphRange(for: NSRange(location: NSMaxRange(paragraf), length: 0)))
            }
            belgeAdaptoru.gorunumuUygula(textStorage, aralik: paragraf, cevresiyle: false)
            bekleyenCevreAraligi = bekleyenCevreAraligi.map { NSUnionRange($0, paragraf) } ?? paragraf
        }
        guard !sayfaYukleniyor, !baglarGuncelleniyor, textStorage.length > 0 else { return }
        baglarGuncelleniyor = true
        defer { baglarGuncelleniyor = false }
        let sinirli = NSIntersectionRange(editedRange, NSRange(location: 0, length: textStorage.length))
        let paragraf = textStorage.mutableString.paragraphRange(for: sinirli)
        // Yalnızca değişen bağ aralığı yazılır. Değişmeyen öznitelik yazımı bile düzenlenen
        // aralığı paragrafa genişletir; yerleşim yöneticisi de imleci bu aralığın sonuna,
        // yani sonraki paragrafın başına taşır (her tuşta imleç atlıyordu).
        var eskiler: [NSRange: String] = [:]
        textStorage.enumerateAttribute(kSayfaBagiAnahtari, in: paragraf) { deger, alt, _ in
            if let hedef = deger as? String { eskiler[alt] = hedef }
        }
        var yeniler: [NSRange: String] = [:]
        // Depo kopyalanmaz; yalnızca düzenlenen paragraf/çoklu yapıştırma aralığı okunur.
        let metin = textStorage.mutableString.substring(with: paragraf)
        for bag in sayfaBaglariniBul(metin) {
            let aralik = NSRange(location: paragraf.location + bag.aralik.location, length: bag.aralik.length)
            var kodVeyaBag = false
            textStorage.enumerateAttributes(in: aralik) { oznitelikler, _, durdur in
                if oznitelikler[kKodBloguAnahtari] != nil || oznitelikler[kSatirIciKodAnahtari] != nil || oznitelikler[kBaglantiAnahtari] != nil || oznitelikler[kKacisliKoseParantezAnahtari] != nil {
                    kodVeyaBag = true; durdur.pointee = true
                }
            }
            if !kodVeyaBag { yeniler[aralik] = bag.hedef }
        }
        let yazilacak = eskiler.contains { yeniler[$0.key] != $0.value } || yeniler.contains { eskiler[$0.key] != $0.value }
        // Bağ adı değişince bağın tamamı yeniden yazılır ve yerleşim yöneticisi imleci bağ
        // sonuna taşır. Seçim burada değiştirilemez; konum not edilir, didChangeText geri koyar.
        if yazilacak, kullaniciYazimi { bagSonrasiImlec = NSMaxRange(editedRange) }
        for (aralik, hedef) in eskiler where yeniler[aralik] != hedef {
            textStorage.removeAttribute(kSayfaBagiAnahtari, range: aralik)
        }
        for (aralik, hedef) in yeniler where eskiler[aralik] != hedef {
            textStorage.addAttribute(kSayfaBagiAnahtari, value: hedef, range: aralik)
        }
    }

    func textStorage(_ textStorage: NSTextStorage, didProcessEditing editedMask: NSTextStorageEditActions,
                     range editedRange: NSRange, changeInLength delta: Int) {
        guard !sayfaYukleniyor, !baglarGuncelleniyor, !yaziOlcegiUygulaniyor, textStorage.length > 0 else { return }
        // Kutu baş/devam sınırı düzenleme bittikten sonra yazılır. Düzenleme sürerken
        // (willProcessEditing) depoya yazmak düzenlemeyi yeniden tetikliyor; uyarı
        // kutusunda seçim ve yazım sırasında uygulamayı kilitleyebiliyordu.
        baglarGuncelleniyor = true
        uyariSinirlariniGuncelle(textStorage, aralik: editedRange)
        baglarGuncelleniyor = false
        // Yerleşim yöneticisi düzenlemeyi bu çağrıdan SONRA işler. Geçici öznitelik değişikliği
        // eski glif tablosunda görüntü geçersizleştirir; belge sonunda silmede NSRangeException
        // atar ve editör tuş almaz olur. Boyama işlem bitince yapılır; bekleyen aralık sonraki
        // düzenlemelerle kaydırılır.
        let sinirli = NSIntersectionRange(editedRange, NSRange(location: 0, length: textStorage.length))
        var aralik = textStorage.mutableString.paragraphRange(for: sinirli)
        if let bekleyen = bekleyenBagBoyamasi {
            let eskiSon = NSMaxRange(editedRange) - delta
            func kaydir(_ konum: Int) -> Int {
                konum < editedRange.location ? konum : konum >= eskiSon ? konum + delta : NSMaxRange(editedRange)
            }
            let bas = kaydir(bekleyen.location)
            aralik = NSUnionRange(aralik, NSRange(location: bas, length: max(0, kaydir(NSMaxRange(bekleyen)) - bas)))
        } else {
            DispatchQueue.main.async { [weak self] in
                guard let self, let aralik = self.bekleyenBagBoyamasi, let depo = self.textStorage else { return }
                self.bekleyenBagBoyamasi = nil
                let sinirli = NSIntersectionRange(aralik, NSRange(location: 0, length: depo.length))
                self.sayfaBaglariniBoya(aralik: depo.mutableString.paragraphRange(for: sinirli))
            }
        }
        bekleyenBagBoyamasi = aralik
    }

    /// Görsel renkler geçicidir; Markdown kaynağı, fontlar ve undo öznitelikleri değişmez.
    func sayfaBaglariniBoya(aralik: NSRange? = nil) {
        guard let depo = textStorage, let yerlesim = layoutManager else { return }
        let aralik = aralik ?? NSRange(location: 0, length: depo.length)
        yerlesim.removeTemporaryAttribute(.foregroundColor, forCharacterRange: aralik)
        yerlesim.removeTemporaryAttribute(.underlineStyle, forCharacterRange: aralik)
        // İçerik penceresinde sayfa dizini yok; bağlar çözülmüş sayılır.
        let baglantilar = (window as? NotPenceresi)?.kenarPaneli.sayfaBaglantilari
        depo.enumerateAttribute(kSayfaBagiAnahtari, in: aralik) { deger, alt, _ in
            guard let hedef = deger as? String else { return }
            let cozuldu = baglantilar.map { $0.coz(hedef) != nil } ?? true
            let renk = bagRengi().withAlphaComponent(cozuldu ? 1 : 0.4)
            yerlesim.addTemporaryAttributes([.foregroundColor: renk], forCharacterRange: alt)
            // Alt çizgi yalnızca sayfa adının altında; emoji ve "[[ ]]" çizilmez.
            let ns = depo.string as NSString
            var ad = alt
            if alt.length > 4, ns.substring(with: NSRange(location: alt.location, length: 2)) == "[[",
               ns.substring(with: NSRange(location: NSMaxRange(alt) - 2, length: 2)) == "]]" {
                ad = NSRange(location: alt.location + 2, length: alt.length - 4)
            }
            yerlesim.addTemporaryAttributes([.underlineStyle: NSUnderlineStyle.single.rawValue], forCharacterRange: ad)
        }
    }

    // MARK: Bağ işaretleri

    /// İmleç bir sayfa bağına girince/çıkınca o bağın "[[ ]]" işaretleri görünür/gizlenir:
    /// bağ okurken yalnızca sayfa adı (tanıtımdaki gibi) görünür, düzenlerken kaynak yazımı.
    /// Gizleme glif düzeyindedir; Markdown ve depo metni değişmez.
    func etkinSayfaBaginiGuncelle() {
        let yeni = imlectekiSayfaBagi()
        guard yeni != etkinSayfaBagi else { return }
        let eskiler = [etkinSayfaBagi, yeni].compactMap { $0 }
        etkinSayfaBagi = yeni
        let yenile = { [weak self] in
            guard let self, let depo = self.textStorage, let yerlesim = self.layoutManager else { return }
            for aralik in eskiler {
                let kirpik = NSIntersectionRange(aralik, NSRange(location: 0, length: depo.length))
                guard kirpik.length > 0 else { continue }
                yerlesim.invalidateGlyphs(forCharacterRange: kirpik, changeInLength: 0, actualCharacterRange: nil)
                yerlesim.invalidateLayout(forCharacterRange: kirpik, actualCharacterRange: nil)
            }
            self.needsDisplay = true
        }
        // Depo düzenlemesi sürerken glifler geçersizlenmez; düzenleme bitince yapılır.
        if textStorage?.editedMask.isEmpty == false { DispatchQueue.main.async(execute: yenile) } else { yenile() }
    }

    private func imlectekiSayfaBagi() -> NSRange? {
        guard let depo = textStorage, depo.length > 0 else { return nil }
        let secim = selectedRange()
        let tumu = NSRange(location: 0, length: depo.length)
        // İmleç bağın hemen önünde ya da hemen arkasındayken de bağ etkindir.
        for konum in [secim.location, secim.location - 1] where konum >= 0 && konum < depo.length {
            var aralik = NSRange()
            if depo.attribute(kSayfaBagiAnahtari, at: konum, longestEffectiveRange: &aralik, in: tumu) != nil { return aralik }
        }
        return nil
    }

    /// Glif üretiminde etkin olmayan bağların işaretleri: ilk "[" sayfa emojisinin yerini
    /// tutan boşluğa (`simgeler`), kalan "[" ve "]]" görünmez gliflere (`gizliler`) dönüşür.
    func bagIsaretleri(_ aralik: NSRange) -> (simgeler: Set<Int>, gizliler: Set<Int>) {
        guard let depo = textStorage, aralik.length > 0 else { return ([], []) }
        let tumu = NSRange(location: 0, length: depo.length)
        let ns = depo.string as NSString
        var simgeler = Set<Int>(), gizliler = Set<Int>()
        depo.enumerateAttribute(kSayfaBagiAnahtari, in: NSIntersectionRange(aralik, tumu)) { deger, alt, _ in
            guard deger != nil else { return }
            var bag = NSRange()
            _ = depo.attribute(kSayfaBagiAnahtari, at: alt.location, longestEffectiveRange: &bag, in: tumu)
            guard bag != etkinSayfaBagi, bag.length > 4,
                  ns.substring(with: NSRange(location: bag.location, length: 2)) == "[[",
                  ns.substring(with: NSRange(location: NSMaxRange(bag) - 2, length: 2)) == "]]" else { return }
            simgeler.insert(bag.location)
            gizliler.formUnion([bag.location + 1, NSMaxRange(bag) - 2, NSMaxRange(bag) - 1])
        }
        return (simgeler, gizliler)
    }

    /// Sayfa bağının adından önce çizilen emoji (bkz. `NotYerlesimYoneticisi`).
    static let sayfaBagiEmojisi = "📄"

    /// Emojinin bağ adının fontundaki genişliği ve ada olan boşluğu.
    func bagSimgesiGenisligi(_ karakter: Int) -> CGFloat {
        let font = textStorage.flatMap { depo in
            karakter + 2 < depo.length ? depo.attribute(.font, at: karakter + 2, effectiveRange: nil) as? NSFont : nil
        } ?? varsayilanFont()
        return Self.bagEmojisiMetni(font).size().width + 3
    }

    static func bagEmojisiMetni(_ font: NSFont) -> NSAttributedString {
        NSAttributedString(string: sayfaBagiEmojisi, attributes: [.font: NSFont.systemFont(ofSize: font.pointSize * 0.85)])
    }

    func layoutManager(_ layoutManager: NSLayoutManager, boundingBoxForControlGlyphAt glyphIndex: Int,
                       for textContainer: NSTextContainer, proposedLineFragment proposedRect: NSRect,
                       glyphPosition: NSPoint, characterIndex charIndex: Int) -> NSRect {
        NSRect(x: glyphPosition.x, y: 0, width: bagSimgesiGenisligi(charIndex), height: proposedRect.height)
    }

    func sayfaBagYaziminiTemizle() {
        typingAttributes.removeValue(forKey: kSayfaBagiAnahtari)
        typingAttributes.removeValue(forKey: kKacisliKoseParantezAnahtari)
    }

    func sayfaBulucusunuGuncelle() {
        guard let depo = textStorage, let pencere = window as? NotPenceresi, pencere.isKeyWindow,
              pencere.firstResponder === self, selectedRange().length == 0, !hasMarkedText() else {
            sayfaBulucusu.gizle(); bagTamamlamaAraligi = nil; return
        }
        let imlec = selectedRange().location
        let ns = depo.mutableString
        let paragraf = ns.paragraphRange(for: NSRange(location: imlec, length: 0))
        let kapsam = NSRange(location: paragraf.location, length: imlec - paragraf.location)
        let bas = ns.range(of: "[[", options: .backwards, range: kapsam)
        guard bas.location != NSNotFound, bas.location != kapatilanBagKonumu,
              depo.attribute(kKodBloguAnahtari, at: bas.location, effectiveRange: nil) == nil,
              depo.attribute(kSatirIciKodAnahtari, at: bas.location, effectiveRange: nil) == nil,
              depo.attribute(kBaglantiAnahtari, at: bas.location, effectiveRange: nil) == nil,
              depo.attribute(kKacisliKoseParantezAnahtari, at: bas.location, effectiveRange: nil) == nil,
              depo.attribute(kKacisliKoseParantezAnahtari, at: bas.location + 1, effectiveRange: nil) == nil else {
            sayfaBulucusu.gizle(); bagTamamlamaAraligi = nil; return
        }
        var kacis = bas.location
        while kacis > paragraf.location, ns.character(at: kacis - 1) == 92 { kacis -= 1 }
        let sorgu = ns.substring(with: NSRange(location: bas.location + 2, length: imlec - bas.location - 2))
        guard (bas.location - kacis) % 2 == 0, !sorgu.contains("]"), !sorgu.contains("[") else {
            sayfaBulucusu.gizle(); bagTamamlamaAraligi = nil; return
        }
        blokMenusu.gizle()
        bagTamamlamaAraligi = NSRange(location: bas.location, length: imlec - bas.location)
        sayfaBulucusu.ara = { [weak pencere] in pencere?.kenarPaneli.sayfaBaglantilari.ara($0) ?? [] }
        sayfaBulucusu.secildi = { [weak self, weak pencere] sayfa in
            guard let self, let pencere, var aralik = self.bagTamamlamaAraligi,
                  let depo = self.textStorage else { return }
            // İmlecin hemen sağındaki mevcut kapanış iki kez yazılmasın.
            if NSMaxRange(aralik) + 2 <= depo.length,
               depo.mutableString.substring(with: NSRange(location: NSMaxRange(aralik), length: 2)) == "]]" { aralik.length += 2 }
            self.bagTamamlamaAraligi = nil
            self.kapatilanBagKonumu = aralik.location
            self.blokYaziminiGuncelle()
            self.sayfaBagYaziminiTemizle()
            let metin = "[[\(pencere.kenarPaneli.sayfaBaglantilari.bagMetni(sayfa.url))]]"
            let yeni = NSAttributedString(string: metin, attributes: self.typingAttributes)
            self.blokDuzenle(aralik, yeni: yeni,
                             secim: NSRange(location: aralik.location + yeni.length, length: 0), yazim: self.typingAttributes)
            self.undoManager?.setActionName("Sayfa Bağlantısı")
        }
        let kare = imlecEkranKaresi(imlec)
        let yerel = convert(pencere.convertFromScreen(kare), from: nil)
        guard visibleRect.intersects(yerel) else { sayfaBulucusu.gizle(); return }
        sayfaBulucusu.gosterSatirIci(kare, pencere: pencere, sorgu: sorgu)
    }

    func sayfaBaginiTikla(noktada nokta: NSPoint) -> Bool {
        guard let depo = textStorage, let yerlesim = layoutManager, let kapsayici = textContainer else { return false }
        let yerel = NSPoint(x: nokta.x - textContainerOrigin.x, y: nokta.y - textContainerOrigin.y)
        let glif = yerlesim.glyphIndex(for: yerel, in: kapsayici)
        guard glif < yerlesim.numberOfGlyphs,
              yerlesim.boundingRect(forGlyphRange: NSRange(location: glif, length: 1), in: kapsayici).contains(yerel) else { return false }
        let konum = yerlesim.characterIndexForGlyph(at: glif)
        guard konum < depo.length, let hedef = depo.attribute(kSayfaBagiAnahtari, at: konum, effectiveRange: nil) as? String else { return false }
        (window as? NotPenceresi)?.sayfaBaginiAc(hedef)
        return true
    }

    /// Açık not, kendi undo yoluyla aralık aralık güncellenir; geçmiş sıfırlanmaz.
    func sayfaBaglariniYenidenYaz(_ hedefler: [String: String]) {
        guard let depo = textStorage else { return }
        var degisiklikler: [(NSRange, String)] = []
        depo.enumerateAttribute(kSayfaBagiAnahtari, in: NSRange(location: 0, length: depo.length)) { deger, aralik, _ in
            guard let hedef = deger as? String, let yeni = hedefler[hedef.trimmingCharacters(in: .whitespaces)] else { return }
            // Yan yana aynı hedefli bağlar tek öznitelik aralığında birleşebilir.
            for bag in sayfaBaglariniBul(depo.mutableString.substring(with: aralik)) {
                degisiklikler.append((NSRange(location: aralik.location + bag.aralik.location, length: bag.aralik.length), "[[\(yeni)]]"))
            }
        }
        guard !degisiklikler.isEmpty else { return }
        breakUndoCoalescing()
        undoManager?.beginUndoGrouping()
        for (aralik, metin) in degisiklikler.reversed() {
            var secim = selectedRange()
            let fark = (metin as NSString).length - aralik.length
            if secim.location >= NSMaxRange(aralik) { secim.location += fark }
            else if NSMaxRange(secim) > aralik.location { secim = NSRange(location: aralik.location + (metin as NSString).length, length: 0) }
            var oznitelikler = depo.attributes(at: aralik.location, effectiveRange: nil)
            oznitelikler.removeValue(forKey: kSayfaBagiAnahtari)
            let yeni = NSAttributedString(string: metin, attributes: oznitelikler)
            blokDuzenle(aralik, yeni: yeni, secim: secim, yazim: typingAttributes)
        }
        undoManager?.endUndoGrouping()
        undoManager?.setActionName("Sayfa Bağlantılarını Güncelle")
        sayfaBagYaziminiTemizle()
    }
}
