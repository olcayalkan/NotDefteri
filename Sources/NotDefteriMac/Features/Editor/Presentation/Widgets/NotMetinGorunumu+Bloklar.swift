import AppKit
import NotDefteriCekirdek

extension NotMetinGorunumu {
    func paragrafAraligi() -> NSRange {
        guard let depo = textStorage else { return selectedRange() }
        return depo.mutableString.paragraphRange(for: selectedRange())
    }

    func blok(_ aralik: NSRange) -> MetinBlogu? {
        guard let depo = textStorage, aralik.location < depo.length else { return nil }
        return MetinBlogu(oznitelik: depo.attribute(kMetinBloguAnahtari, at: aralik.location, effectiveRange: nil))
    }

    /// Yalnızca yazım, görünüm işaretinin özniteliğini devralırsa kullanıcı metni kayıt dışında kalır.
    /// Yalnızca anlamsal anahtarlar düzenlenir; font/renk `typingAttributes` atamasında türetilir.
    /// `secimiDuzenle`: imleç blok işaretinin içindeyse işaret sonrasına alınır (yazmadan önce);
    /// seçim değişiminde (yön tuşları) yalnızca yazım öznitelikleri tazelenir, imleç oynatılmaz.
    func blokYaziminiGuncelle(secimiDuzenle: Bool = true) {
        guard let depo = textStorage else { return }
        var oznitelikler = typingAttributes
        let oncekiBlok = MetinBlogu(oznitelik: oznitelikler[kMetinBloguAnahtari])
        oznitelikler.removeValue(forKey: kBlokIsaretiAnahtari)
        oznitelikler.removeValue(forKey: kBosKodSatiriAnahtari)
        // NSString deposu, her tuşta tüm belgeyi Swift String'e kopyalamayı önler.
        let aralik = depo.mutableString.paragraphRange(for: NSRange(location: selectedRange().location, length: 0))
        if let blok = blok(aralik) {
            oznitelikler.merge(blok.oznitelikler) { _, yeni in yeni }
        } else {
            for anahtar in [kMetinBloguAnahtari, kUyariKutusuAnahtari, kParagrafGeometrisiAnahtari, kMarkdownKaynakAnahtari] {
                oznitelikler.removeValue(forKey: anahtar)
            }
            if oncekiBlok?.tur == .uyari { oznitelikler.removeValue(forKey: kBlokKimligiAnahtari) }
        }
        let baslik = aralik.location < depo.length
            ? depo.attribute(kBaslikSeviyesiAnahtari, at: aralik.location, effectiveRange: nil) as? Int : nil
        if let baslik {
            oznitelikler[kBaslikSeviyesiAnahtari] = baslik
        } else if oznitelikler[kBaslikSeviyesiAnahtari] != nil {
            // Başlıktan çıkan yazım düz gövde fontuna döner.
            oznitelikler.removeValue(forKey: kBaslikSeviyesiAnahtari)
            for anahtar in kFontAnlamAnahtarlari { oznitelikler.removeValue(forKey: anahtar) }
        }
        let kod = aralik.location < depo.length
            ? depo.attribute(kKodBloguAnahtari, at: aralik.location, effectiveRange: nil) as? [String: String] : nil
        if let kod {
            // Kod fontu düz eş aralıklıdır; kalın/italik devralınmaz, punto korunur.
            oznitelikler.merge(kodBloguOznitelikleri(kod)) { _, yeni in yeni }
            oznitelikler.removeValue(forKey: kKalinAnahtari)
            oznitelikler.removeValue(forKey: kItalikAnahtari)
        } else if oznitelikler[kKodBloguAnahtari] != nil {
            // Belge sonu da dahil: kutunun altındaki boş satır kutunun dışındadır; yazım son
            // karakterden (kutunun satır sonu) kod devralınca yazı çerçevenin dışında koda giriyordu.
            for anahtar in [kKodBloguAnahtari, kKodBloguDiliAnahtari, kBlokKimligiAnahtari] + kFontAnlamAnahtarlari {
                oznitelikler.removeValue(forKey: anahtar)
            }
        }
        typingAttributes = oznitelikler
        if secimiDuzenle, selectedRange().length == 0, aralik.length > 0 {
            let isaret = blokIsaretiUzunlugu(depo, konum: aralik.location)
            if selectedRange().location < aralik.location + isaret {
                setSelectedRange(NSRange(location: aralik.location + isaret, length: 0))
                typingAttributes = oznitelikler
            }
        }
    }

    /// Düz gövde: anlamsal öznitelik yok, görünüm adaptörden gelir.
    private var duzYazim: [NSAttributedString.Key: Any] { [:] }

    /// Yalnızca yapısal değişimde komşu liste taranır; normal yazım bu yola girmez.
    private func listeAraliginiGenislet(_ aralik: NSRange) -> NSRange {
        guard let depo = textStorage else { return aralik }
        let ns = depo.mutableString
        var bas = aralik.location
        var son = NSMaxRange(aralik)
        while bas > 0 {
            let onceki = ns.paragraphRange(for: NSRange(location: bas - 1, length: 0))
            guard blok(onceki)?.listeMi == true else { break }
            bas = onceki.location
        }
        while son < ns.length {
            let sonraki = ns.paragraphRange(for: NSRange(location: son, length: 0))
            guard blok(sonraki)?.listeMi == true, sonraki.length > 0 else { break }
            son = NSMaxRange(sonraki)
        }
        return NSRange(location: bas, length: son - bas)
    }

    /// Metin, öznitelik, seçim ve yazım biçimi tek geri alma kaydıdır.
    func blokDuzenle(_ aralik: NSRange, yeni: NSAttributedString, secim: NSRange,
                             yazim: [NSAttributedString.Key: Any], numarala: Bool = false,
                             geriMetin: NSAttributedString? = nil, geriSecim: NSRange? = nil) {
        guard let depo = textStorage, NSMaxRange(aralik) <= depo.length else { return }
        let kapsam = numarala ? listeAraliginiGenislet(aralik) : aralik
        let eski = depo.attributedSubstring(from: kapsam)
        let eklenecek = NSMutableAttributedString(attributedString: eski)
        let yerel = NSRange(location: aralik.location - kapsam.location, length: aralik.length)
        eklenecek.replaceCharacters(in: yerel, with: yeni)
        var yeniSecim = NSRange(location: secim.location - kapsam.location, length: secim.length)
        if numarala { blokNumaralariniGuncelle(eklenecek, secim: &yeniSecim) }
        yeniSecim.location += kapsam.location
        let geri = NSMutableAttributedString(attributedString: eski)
        if let geriMetin { geri.replaceCharacters(in: yerel, with: geriMetin) }
        let eskiSecim = geriSecim ?? selectedRange()
        let eskiYazim = typingAttributes
        let yonetici = undoManager
        if yonetici?.isUndoing != true && yonetici?.isRedoing != true { breakUndoCoalescing() }
        yonetici?.disableUndoRegistration()
        blokDuzenleniyor = true
        let izin = shouldChangeText(in: kapsam, replacementString: eklenecek.string)
        if izin {
            depo.beginEditing()
            depo.replaceCharacters(in: kapsam, with: eklenecek)
            depo.endEditing()
            setSelectedRange(yeniSecim)
            typingAttributes = yazim
        }
        blokDuzenleniyor = false
        yonetici?.enableUndoRegistration()
        guard izin else { return }
        yonetici?.registerUndo(withTarget: self) { gorunum in
            gorunum.blokDuzenle(NSRange(location: kapsam.location, length: eklenecek.length),
                                yeni: geri, secim: eskiSecim, yazim: eskiYazim)
        }
        yonetici?.setActionName("Blok Biçimi")
        didChangeText()
        needsDisplay = true
    }

    func blokKisayolunuUygula(_ tamamlayici: String) -> Bool {
        guard isEditable, !blokDuzenleniyor, selectedRange().length == 0, let depo = textStorage else { return false }
        let paragraf = paragrafAraligi()
        guard blok(paragraf) == nil, typingAttributes[kKodBloguAnahtari] == nil, typingAttributes[kSatirIciKodAnahtari] == nil else { return false }
        let secim = selectedRange()
        let onEk = depo.mutableString.substring(with: NSRange(location: paragraf.location, length: secim.location - paragraf.location))
        let seviye = ["#": 1, "##": 2, "###": 3][onEk]
        let cozum = metinBlogunuCozumle(onEk + (tamamlayici == " " ? " " : ""))
        if tamamlayici == "\n" {
            guard cozum?.blok.tur == .ayirici,
                  depo.mutableString.substring(with: paragraf).trimmingCharacters(in: .newlines) == onEk else { return false }
        } else {
            guard seviye != nil || (cozum != nil && cozum!.uzunluk == (onEk as NSString).length + 1 && cozum!.blok.tur != .ayirici) else { return false }
        }
        blokTamamlayicisiniYaz(tamamlayici)
        guard selectedRange().location == secim.location + 1, selectedRange().length == 0 else { return true }
        if let seviye {
            baslikUygula(seviye, komutAraligi: NSRange(location: paragraf.location, length: (onEk as NSString).length + 1))
            return true
        }
        let tamamlanmisParagraf = NSRange(location: paragraf.location, length: paragraf.length + 1)
        let geri = depo.attributedSubstring(from: tamamlanmisParagraf)
        let yeni = NSMutableAttributedString(attributedString: geri)
        yeni.deleteCharacters(in: NSRange(location: 0, length: (onEk as NSString).length + (tamamlayici == " " ? 1 : 0)))
        var yazim = duzYazim
        var blok = cozum!.blok
        blok.kaynakOnEk = nil
        let isaret = blokIsaretiniUret(blok)
        blokBiciminiUygula(blok, metne: yeni, aralik: NSRange(location: 0, length: yeni.length))
        if blok.tur != .ayirici { yazim.merge(blok.oznitelikler) { _, yeni in yeni } }
        yeni.insert(isaret, at: 0)
        if blok.tur == .uyari { kutuAltinaBosSatirEkle(yeni, paragraf: tamamlanmisParagraf) }
        blokDuzenle(tamamlanmisParagraf, yeni: yeni,
                    secim: NSRange(location: paragraf.location + isaret.length + (tamamlayici == "\n" ? 1 : 0), length: 0),
                    yazim: yazim, numarala: cozum?.blok.listeMi == true)
        return true
    }

    func baslikUygula(_ seviye: Int, komutAraligi: NSRange? = nil, tamamlayici: String? = nil) {
        guard let depo = textStorage else { return }
        let paragraf = paragrafAraligi()
        let yeni = NSMutableAttributedString(attributedString: depo.attributedSubstring(from: paragraf))
        var geriMetin: NSMutableAttributedString?
        var geriSecim: NSRange?
        var secim = selectedRange()
        if let komutAraligi {
            if let tamamlayici {
                geriMetin = NSMutableAttributedString(attributedString: yeni)
                geriMetin?.insert(NSAttributedString(string: tamamlayici, attributes: duzYazim),
                                  at: NSMaxRange(komutAraligi) - paragraf.location)
                geriSecim = NSRange(location: NSMaxRange(komutAraligi) + (tamamlayici as NSString).length, length: 0)
            }
            yeni.deleteCharacters(in: NSRange(location: komutAraligi.location - paragraf.location, length: komutAraligi.length))
            secim = NSRange(location: komutAraligi.location, length: 0)
        }
        var isaretler: [NSRange] = []
        yeni.enumerateAttribute(kBlokIsaretiAnahtari, in: NSRange(location: 0, length: yeni.length)) { deger, aralik, _ in
            if deger as? Bool == true { isaretler.append(aralik) }
        }
        for aralik in isaretler.reversed() {
            yeni.deleteCharacters(in: aralik)
            let bas = paragraf.location + aralik.location
            let son = bas + aralik.length
            func yeniKonum(_ konum: Int) -> Int { konum >= son ? konum - aralik.length : max(bas, konum) }
            let yeniBas = secim.location < bas ? secim.location : yeniKonum(secim.location)
            let yeniSon = NSMaxRange(secim) < bas ? NSMaxRange(secim) : yeniKonum(NSMaxRange(secim))
            secim = NSRange(location: yeniBas, length: yeniSon - yeniBas)
        }
        secim.length = min(secim.length, max(0, paragraf.location + yeni.length - secim.location))
        blokBiciminiKaldir(yeni)
        let tumu = NSRange(location: 0, length: yeni.length)
        yeni.removeAttribute(kKodBloguAnahtari, range: tumu)
        yeni.removeAttribute(kKodBloguDiliAnahtari, range: tumu)
        // Başlık da düz metin de paragrafın tek fontunu alır: kalın/italik/punto düşer.
        fontAnlamlariniKaldir(yeni, aralik: tumu)
        var yazim = duzYazim
        if seviye > 0 {
            yazim[kBaslikSeviyesiAnahtari] = seviye
            if yeni.length == 0 {
                var isaretOznitelikleri = yazim
                isaretOznitelikleri[kBlokIsaretiAnahtari] = true
                yeni.append(NSAttributedString(string: "\u{200B}", attributes: isaretOznitelikleri))
                secim.location += 1
            }
            yeni.addAttributes(yazim, range: NSRange(location: 0, length: yeni.length))
        } else {
            yeni.removeAttribute(kBaslikSeviyesiAnahtari, range: NSRange(location: 0, length: yeni.length))
        }
        blokDuzenle(paragraf, yeni: yeni, secim: secim, yazim: yazim, numarala: blok(paragraf)?.listeMi == true,
                    geriMetin: geriMetin, geriSecim: geriSecim)
    }

    func bloktaYeniSatir(koddanCik: Bool = false) -> Bool {
        guard let depo = textStorage,
              let degisim = yapiEnterKurali(depo, imlec: selectedRange(), koddanCik: koddanCik) else { return false }
        blokDuzenle(degisim.aralik, yeni: degisim.metin,
                    secim: NSRange(location: degisim.imlec, length: 0), yazim: degisim.yazim)
        return true
    }

    func blokDevamindaGeriSil() -> Bool {
        guard isEditable, let depo = textStorage,
              let degisim = yapiDevamindaGeriSil(depo, imlec: selectedRange()) else { return false }
        blokDuzenle(degisim.aralik, yeni: degisim.metin,
                    secim: NSRange(location: degisim.imlec, length: 0), yazim: degisim.yazim)
        return true
    }

    func blokGirintisiniDegistir(_ fark: Int) -> Bool {
        guard let depo = textStorage else { return false }
        let paragraf = paragrafAraligi()
        let yeni = NSMutableAttributedString(attributedString: depo.attributedSubstring(from: paragraf))
        var konum = 0
        var degisti = false
        var numarala = false
        var yazim = typingAttributes
        while konum < yeni.length {
            let alt = (yeni.string as NSString).paragraphRange(for: NSRange(location: konum, length: 0))
            if var blok = MetinBlogu(oznitelik: yeni.attribute(kMetinBloguAnahtari, at: konum, effectiveRange: nil)),
               blok.tur != .ayirici, blok.tur != .uyari {
                blok.seviye = max(0, blok.seviye + fark)
                blok.kaynakOnEk = nil
                blokBiciminiUygula(blok, metne: yeni, aralik: alt)
                degisti = true
                numarala = numarala || blok.listeMi
                if konum == 0 { yazim.merge(blok.oznitelikler) { _, yeni in yeni } }
            }
            konum = NSMaxRange(alt)
        }
        guard degisti else { return false }
        blokDuzenle(paragraf, yeni: yeni, secim: selectedRange(), yazim: yazim, numarala: numarala)
        return true
    }

    func satirBasindaBicimiKaldir() -> Bool {
        guard selectedRange().length == 0, let depo = textStorage else { return false }
        let paragraf = paragrafAraligi()
        let eski = depo.attributedSubstring(from: paragraf)
        guard selectedRange().location <= paragraf.location + blokIsaretiUzunlugu(eski) else { return false }
        if eski.length > 0, eski.attribute(kBaslikSeviyesiAnahtari, at: 0, effectiveRange: nil) != nil {
            baslikUygula(0)
            return true
        }
        guard let blok = blok(paragraf) else { return false }
        let yeni = NSMutableAttributedString(attributedString: eski)
        yeni.deleteCharacters(in: NSRange(location: 0, length: blokIsaretiUzunlugu(eski)))
        blokBiciminiKaldir(yeni)
        blokDuzenle(paragraf, yeni: yeni, secim: NSRange(location: paragraf.location, length: 0),
                    yazim: duzYazim, numarala: blok.listeMi)
        return true
    }

    func yapilacakKutusunuDegistir(noktada nokta: NSPoint) -> Bool {
        guard isEditable, let depo = textStorage else { return false }
        let konum = characterIndexForInsertion(at: nokta)
        let paragraf = depo.mutableString.paragraphRange(for: NSRange(location: min(konum, depo.length), length: 0))
        guard var blok = blok(paragraf), blok.tur == .yapilacak else { return false }
        // Tıklama alanı çizilen kutudur; görünmez işaret karakteri küçük fontla dizilir.
        let cizilen = (layoutManager as? NotYerlesimYoneticisi)?.yapilacakKutusu(paragraf.location)?.kare
        guard let kare = (cizilen ?? guvenliKare(karakter: NSRange(location: paragraf.location, length: 1)))?
            .offsetBy(dx: textContainerOrigin.x, dy: textContainerOrigin.y).insetBy(dx: -4, dy: -3),
              kare.contains(nokta) else { return false }
        blok.tamamlandi.toggle()
        blok.kaynakOnEk = nil
        let yeni = NSMutableAttributedString(attributedString: depo.attributedSubstring(from: paragraf))
        yeni.replaceCharacters(in: NSRange(location: 0, length: blokIsaretiUzunlugu(yeni)), with: blokIsaretiniUret(blok))
        blokBiciminiUygula(blok, metne: yeni, aralik: NSRange(location: 0, length: yeni.length))
        var yazim = typingAttributes
        if selectedRange().location >= paragraf.location, selectedRange().location < NSMaxRange(paragraf) {
            yazim.merge(blok.oznitelikler) { _, yeni in yeni }
        }
        blokDuzenle(paragraf, yeni: yeni, secim: selectedRange(), yazim: yazim)
        return true
    }

    func blokCizgileriniCiz(_ kirliAlan: NSRect) {
        guard let depo = textStorage, let yerlesim = layoutManager, let kapsayici = textContainer else { return }
        // Görünür alanla kırpılmaz; önceden çizilen bölgede de çizgi olmalı (bkz. cerceveliBloklariCiz).
        let alan = kirliAlan.offsetBy(dx: -textContainerOrigin.x, dy: -textContainerOrigin.y)
        let glifler = yerlesim.glyphRange(forBoundingRect: alan, in: kapsayici)
        let karakterler = yerlesim.characterRange(forGlyphRange: glifler, actualGlyphRange: nil)
        var sonParagraf = -1
        depo.enumerateAttribute(kMetinBloguAnahtari, in: karakterler) { deger, aralik, _ in
            guard let blok = MetinBlogu(oznitelik: deger), blok.tur == .alinti || blok.tur == .ayirici else { return }
            var konum = aralik.location
            while konum < NSMaxRange(aralik) {
                let paragraf = depo.mutableString.paragraphRange(for: NSRange(location: konum, length: 0))
                if paragraf.location != sonParagraf {
                    sonParagraf = paragraf.location
                    guard let kare = guvenliKare(karakter: paragraf)?
                        .offsetBy(dx: textContainerOrigin.x, dy: textContainerOrigin.y) else { konum = NSMaxRange(paragraf); continue }
                    let cizgi = NSBezierPath()
                    kMetinRenk.withAlphaComponent(0.3).setStroke()
                    cizgi.lineWidth = blok.tur == .alinti ? 2 : 1
                    let x = textContainerOrigin.x + kapsayici.lineFragmentPadding + CGFloat(blok.seviye) * 24
                    if blok.tur == .alinti {
                        cizgi.move(to: NSPoint(x: x + 8, y: kare.minY))
                        cizgi.line(to: NSPoint(x: x + 8, y: kare.maxY))
                    } else {
                        cizgi.move(to: NSPoint(x: x, y: kare.midY))
                        cizgi.line(to: NSPoint(x: textContainerOrigin.x + kapsayici.size.width - kapsayici.lineFragmentPadding, y: kare.midY))
                    }
                    cizgi.stroke()
                }
                konum = NSMaxRange(paragraf)
            }
        }
    }
}

extension NotMetinGorunumu {
    /// Menü de ortak paragraf biçimi ve tek işlem undo yolunu kullanır.
    /// Yeni uyarı/kod kutusunun altında boş bir normal satır bırakılır: kutu belgenin sonunda
    /// kalmaz, altına yazmak için kutudan çıkmak gerekmez. Altında zaten boş satır varsa eklenmez.
    func kutuAltinaBosSatirEkle(_ yeni: NSMutableAttributedString, paragraf: NSRange) {
        guard let depo = textStorage, yeni.length > 0 else { return }
        let ns = depo.string as NSString
        if NSMaxRange(paragraf) < ns.length {
            let alt = ns.paragraphRange(for: NSRange(location: NSMaxRange(paragraf), length: 0))
            let bos = ns.substring(with: alt).trimmingCharacters(in: .newlines).isEmpty
            let yapili = (kKutuAnahtarlari + [kMetinBloguAnahtari]).contains {
                depo.attribute($0, at: alt.location, effectiveRange: nil) != nil
            }
            if bos && !yapili { return }
        }
        if !yeni.string.hasSuffix("\n") {
            // Kutunun satırını kapatan satır sonu kutuya aittir ama görünmez işaretin parçası değildir.
            var kutu = yeni.attributes(at: yeni.length - 1, effectiveRange: nil)
            kutu[kBlokIsaretiAnahtari] = nil
            yeni.append(NSAttributedString(string: "\n", attributes: kutu))
        }
        yeni.append(NSAttributedString(string: "\n", attributes: duzYazim))
    }

    /// Satır sonu zaten varsa tıklama satır çoğaltmaz, yoksa paragrafı kapatan satır sonu
    /// eklenir ve imleç yeni düz paragrafa geçer; liste/alıntı devamı açılmaz.
    func sonaDuzSatirSonuEkle() -> Bool {
        guard isEditable, let depo = textStorage, depo.length > 0 else { return false }
        // Satır sonu ait olduğu paragrafın özniteliklerini taşır (paragrafın parçasıdır),
        // ama blok işareti/sahte boş kod satırı işareti satır sonuna geçmez.
        var oznitelikler = depo.attributes(at: depo.length - 1, effectiveRange: nil)
        oznitelikler.removeValue(forKey: kBlokIsaretiAnahtari)
        oznitelikler.removeValue(forKey: kBosKodSatiriAnahtari)
        blokDuzenle(NSRange(location: depo.length, length: 0),
                    yeni: NSAttributedString(string: "\n", attributes: oznitelikler),
                    secim: NSRange(location: depo.length + 1, length: 0),
                    yazim: duzYazim)
        return true
    }

    /// Ctrl+Enter kutudan çıkar: altında zaten boş normal satır varsa imleç oraya geçer, yeni
    /// satır eklenmez (kutu eklenirken bırakılan boş satır her çıkışta çoğalmasın).
    func kutuAltindakiBosSatiraGec() -> Bool {
        guard let depo = textStorage, selectedRange().length == 0,
              let hedef = kutuAltindakiBosSatirKonumu(depo, konum: selectedRange().location) else { return false }
        setSelectedRange(NSRange(location: hedef, length: 0))
        typingAttributes = duzYazim
        scrollRangeToVisible(selectedRange())
        return true
    }

    func kutudanCik() -> Bool { kutuAltindakiBosSatiraGec() || bloktaYeniSatir(koddanCik: true) }

    /// Kutu (kod/uyarı) ile dışındaki satır silmeyle birleşmez. Birleşen satırın yarısı kutu,
    /// yarısı düz kalıyor; dışarıdaki yazı çerçevenin içinde görünüp kayıtta dışarıda kalıyordu.
    /// Sınırdaki boş düz satır silinir; dolu satırda geri silme imleci kutunun sonuna taşır,
    /// ileri silme bir şey yapmaz. `ileri`: silinecek satır sonu imlecin sağında mı?
    func kutuSinirindaSil(ileri: Bool) -> Bool {
        guard isEditable, !hasMarkedText(), selectedRange().length == 0, let depo = textStorage else { return false }
        let ns = depo.mutableString
        let sinir = selectedRange().location - (ileri ? 0 : 1), altBas = sinir + 1
        guard sinir >= 0, sinir < ns.length, ns.character(at: sinir) == 10 else { return false }
        func kutu(_ konum: Int) -> NSObject? {
            guard konum < ns.length else { return nil }
            return kKutuAnahtarlari.lazy.compactMap { depo.attribute($0, at: konum, effectiveRange: nil) as? NSObject }.first
        }
        func bosDuz(_ konum: Int) -> Bool {
            guard konum < ns.length else { return true }
            return ns.character(at: konum) == 10 && kutu(konum) == nil
                && depo.attribute(kMetinBloguAnahtari, at: konum, effectiveRange: nil) == nil
                && depo.attribute(kBaslikSeviyesiAnahtari, at: konum, effectiveRange: nil) == nil
        }
        let ust = kutu(sinir), alt = kutu(altBas)
        guard ust != alt else { return false }
        guard ust != nil else {
            // Kutunun üstündeki düz satır: boşsa olağan silme satırı kaldırır, kutu bütün kalır.
            let ustBas = ns.paragraphRange(for: NSRange(location: sinir, length: 0)).location
            return !(ileri && ustBas == sinir && bosDuz(sinir))
        }
        if alt == nil, altBas < ns.length, bosDuz(altBas) {
            blokDuzenle(NSRange(location: altBas, length: 1), yeni: NSAttributedString(),
                        secim: NSRange(location: sinir, length: 0), yazim: typingAttributes)
        } else if !ileri {
            setSelectedRange(NSRange(location: sinir, length: 0))
        }
        blokYaziminiGuncelle()
        return true
    }

    func menuBlogunuUygula(_ blok: MetinBlogu?, kod: Bool = false, komutAraligi: NSRange) {
        guard let depo = textStorage else { return }
        let paragraf = depo.mutableString.paragraphRange(for: selectedRange())
        let yeni = NSMutableAttributedString(attributedString: depo.attributedSubstring(from: paragraf))
        yeni.deleteCharacters(in: NSRange(location: komutAraligi.location - paragraf.location, length: komutAraligi.length))
        var isaretler: [NSRange] = []
        yeni.enumerateAttribute(kBlokIsaretiAnahtari, in: NSRange(location: 0, length: yeni.length)) { deger, alt, _ in
            if deger as? Bool == true { isaretler.append(alt) }
        }
        for alt in isaretler.reversed() { yeni.deleteCharacters(in: alt) }
        blokBiciminiKaldir(yeni)
        let tumu = NSRange(location: 0, length: yeni.length)
        yeni.removeAttribute(kBaslikSeviyesiAnahtari, range: tumu)
        yeni.removeAttribute(kKodBloguAnahtari, range: tumu)
        yeni.removeAttribute(kKodBloguDiliAnahtari, range: tumu)
        fontAnlamlariniKaldir(yeni, aralik: tumu)
        var yazim = duzYazim
        var isaretUzunlugu = 0
        if let blok {
            blokBiciminiUygula(blok, metne: yeni, aralik: tumu)
            let isaret = blokIsaretiniUret(blok)
            yeni.insert(isaret, at: 0)
            isaretUzunlugu = isaret.length
            if blok.tur != .ayirici { yazim.merge(blok.oznitelikler) { _, yeni in yeni } }
        } else if kod {
            yazim = kodBloguOznitelikleri(kodBloguSinirlari(acilis: "```\n", kapanis: "```\n"))
            yeni.addAttributes(yazim, range: tumu)
            var isaret = yazim
            isaret[kBlokIsaretiAnahtari] = true
            yeni.insert(NSAttributedString(string: "\u{200B}", attributes: isaret), at: 0)
            isaretUzunlugu = 1
        }
        if kod || blok?.tur == .uyari { kutuAltinaBosSatirEkle(yeni, paragraf: paragraf) }
        blokDuzenle(paragraf, yeni: yeni,
                    secim: NSRange(location: paragraf.location + isaretUzunlugu, length: 0),
                    yazim: yazim, numarala: blok?.listeMi == true)
    }
}

extension NotMetinGorunumu {
    /// Karakter aralığının kapsayıcı koordinatındaki kutusu; belge dışı/boş aralıkta nil.
    /// Geçersiz glif indeksi AppKit'e hiç iletilmez (konsol uyarısı + NSNotFound).
    func guvenliKare(karakter aralik: NSRange) -> NSRect? {
        guard let depo = textStorage, let yerlesim = layoutManager, let kapsayici = textContainer,
              aralik.location != NSNotFound else { return nil }
        let kirpilmis = NSIntersectionRange(aralik, NSRange(location: 0, length: depo.length))
        guard kirpilmis.length > 0, !katlama.gizliMi(kirpilmis.location) else { return nil }
        let glifler = yerlesim.glyphRange(forCharacterRange: kirpilmis, actualCharacterRange: nil)
        guard glifler.location != NSNotFound, NSMaxRange(glifler) <= yerlesim.numberOfGlyphs else { return nil }
        return yerlesim.boundingRect(forGlyphRange: glifler, in: kapsayici)
    }

    /// İmlecin ekran karesi. Belge sonunda firstRect(forCharacterRange:) var olmayan glif 14'ü
    /// sorguladığından orada extraLineFragmentRect / son satır kullanılır.
    func imlecEkranKaresi(_ konum: Int) -> NSRect {
        guard let depo = textStorage, let yerlesim = layoutManager, let kapsayici = textContainer,
              let pencere = window else { return .zero }
        guard konum >= depo.length else {
            return firstRect(forCharacterRange: NSRange(location: konum, length: 0), actualRange: nil)
        }
        yerlesim.ensureLayout(for: kapsayici)
        var kare = yerlesim.extraLineFragmentRect
        if kare.isEmpty, yerlesim.numberOfGlyphs > 0 {
            let son = yerlesim.lineFragmentUsedRect(forGlyphAt: yerlesim.numberOfGlyphs - 1, effectiveRange: nil)
            kare = NSRect(x: son.maxX, y: son.minY, width: 0, height: son.height)
        }
        kare = kare.offsetBy(dx: textContainerOrigin.x, dy: textContainerOrigin.y)
        kare.size.width = 0
        return pencere.convertToScreen(convert(kare, to: nil))
    }
}
