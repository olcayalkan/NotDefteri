import AppKit
import NotDefteriCekirdek

extension NotMetinGorunumu {
    func uyariKutulariniCiz(_ kirliAlan: NSRect) {
        cerceveliBloklariCiz(kirliAlan, anahtar: kUyariKutusuAnahtari)
    }

    /// Kirli aralık yalnızca adayları bulur; geometri her zaman tam bloktan gelir.
    func cerceveliBlokAraliklari(_ aralik: NSRange, anahtar: NSAttributedString.Key) -> [NSRange] {
        guard let depo = textStorage else { return [] }
        let tumu = NSRange(location: 0, length: depo.length)
        var sonuc: [NSRange] = [], gorulen = Set<Int>()
        depo.enumerateAttribute(anahtar, in: NSIntersectionRange(aralik, tumu)) { deger, alt, _ in
            guard deger != nil else { return }
            var blok = NSRange()
            _ = depo.attribute(anahtar, at: alt.location, longestEffectiveRange: &blok, in: tumu)
            if gorulen.insert(blok.location).inserted { sonuc.append(blok) }
        }
        return sonuc
    }

    /// TextKit belgenin ilk satırına üst paragraf boşluğu vermez; belge kutuyla başlayınca kutunun üst
    /// kenarı metin alanının dışına taşıp kesiliyordu. Kutu ilk satırda da kendi boşluğunu alır;
    /// diğer paragraflar paragraf stilindeki değeri aynen kullanır.
    func layoutManager(_ layoutManager: NSLayoutManager, paragraphSpacingBeforeGlyphAt glyphIndex: Int,
                       withProposedLineFragmentRect rect: NSRect) -> CGFloat {
        guard let depo = textStorage, depo.length > 0 else { return 0 }
        // Belge sonundaki ekstra satır yeni boş paragraftır; bir önceki paragrafın kutu üst
        // boşluğunu devralmaz. Devralınca imleç yazının 10 punto altında durup ilk tuşta sıçrıyordu.
        guard glyphIndex < layoutManager.numberOfGlyphs else { return 0 }
        let konum = min(layoutManager.characterIndexForGlyph(at: glyphIndex), depo.length - 1)
        if rect.minY <= 0, !kKutuAnahtarlari.contains(where: { depo.attribute($0, at: konum, effectiveRange: nil) != nil }) { return 0 }
        return (depo.attribute(.paragraphStyle, at: konum, effectiveRange: nil) as? NSParagraphStyle)?.paragraphSpacingBefore ?? 0
    }

    func blokCerceveKaresi(_ aralik: NSRange, anahtar: NSAttributedString.Key) -> NSRect? {
        guard let depo = textStorage, let kapsayici = textContainer,
              let kare = guvenliKare(karakter: aralik) else { return nil }
        let blok = MetinBlogu(oznitelik: depo.attribute(kMetinBloguAnahtari, at: aralik.location, effectiveRange: nil))
        let girinti = anahtar == kKodBloguAnahtari ? 0 : CGFloat(blok?.seviye ?? 0) * 24
        // Belge sonundaki kutunun karesi, görünmez son satırı da içerir; kutunun altında boşluk kalıyordu.
        var alt = kare.maxY
        if NSMaxRange(aralik) == depo.length, let son = layoutManager?.extraLineFragmentRect, !son.isEmpty {
            let stil = depo.attribute(.paragraphStyle, at: depo.length - 1, effectiveRange: nil) as? NSParagraphStyle
            alt = min(alt, son.minY - (stil?.paragraphSpacing ?? 0))
        }
        return NSRect(x: textContainerOrigin.x + kapsayici.lineFragmentPadding + girinti,
                      y: textContainerOrigin.y + kare.minY - kKutuIcBoslugu,
                      width: max(0, kapsayici.size.width - kapsayici.lineFragmentPadding * 2 - girinti),
                      height: alt - kare.minY + kKutuIcBoslugu * 2)
    }

    func cerceveliBloklariCiz(_ kirliAlan: NSRect, anahtar: NSAttributedString.Key) {
        guard let depo = textStorage, let yerlesim = layoutManager, let kapsayici = textContainer else { return }
        // Görünür alanla kırpılmaz: AppKit kaydırma için görünür alanın üstünü/altını önceden çizer;
        // orada metin çizilip kutu çizilmeyince kaydırınca kutunun üst/alt parçaları kopuk kalıyordu.
        let kirpma = kirliAlan
        guard !kirpma.isEmpty else { return }
        let alan = kirpma.insetBy(dx: -7, dy: -(kKutuIcBoslugu + 4)).offsetBy(dx: -textContainerOrigin.x, dy: -textContainerOrigin.y)
        let glifler = yerlesim.glyphRange(forBoundingRect: alan, in: kapsayici)
        var karakterler = yerlesim.characterRange(forGlyphRange: glifler, actualGlyphRange: nil)
        if glifler.length == 0, depo.length > 0,
           yerlesim.extraLineFragmentRect.insetBy(dx: -7, dy: -(kKutuIcBoslugu + 4)).intersects(alan) {
            karakterler = NSRange(location: depo.length - 1, length: 1)
        }
        // Belge sonunun extra-line alanında glif yoktur; son karakterin kutusu
        // alt kenarı yine de kapsar. Komşu karakterler yalnızca aday bulur.
        let bas = max(0, karakterler.location - 1)
        let son = min(depo.length, NSMaxRange(karakterler) + 1)
        let adaylar = NSRange(location: bas, length: max(0, son - bas))
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSBezierPath(rect: kirpma).addClip()
        for aralik in cerceveliBlokAraliklari(adaylar, anahtar: anahtar) {
            guard let kare = blokCerceveKaresi(aralik, anahtar: anahtar), kare.intersects(kirpma) else { continue }
            // AppKit düzenlemede yalnızca değişen satırları kirletir; kutu o satırlardan uzunsa
            // dışarıda kalan parçası eski pikselleriyle kalıyordu (kutunun yarısı görünmüyordu).
            // Eksik parça görünür alanla sınırlı olarak bir sonraki çizimde tamamlanır.
            let eksik = kare.intersection(visibleRect)
            if !eksik.isEmpty, !kirpma.contains(eksik) { setNeedsDisplay(eksik) }
            guard anahtar != kKodBloguAnahtari else { blokCercevesiniCiz(kare, renk: kMetinRenk, cizgi: 0.7); continue }
            let blok = MetinBlogu(oznitelik: depo.attribute(kMetinBloguAnahtari, at: aralik.location, effectiveRange: nil))
            let r = uyariRengi(blok?.renk ?? "").ekran
            blokCercevesiniCiz(kare, renk: NSColor(srgbRed: r.r, green: r.g, blue: r.b, alpha: 1), cizgi: kUyariCizgiOpakligi,
                               dolgu: kUyariDolguOpakligi)
        }
    }

    func blokCercevesiniCiz(_ kare: NSRect, renk: NSColor, cizgi: CGFloat, dolgu: CGFloat = kKutuDolguOpakligi) {
        let cerceve = NSBezierPath(roundedRect: kare.insetBy(dx: 0.5, dy: 0.5), xRadius: 6, yRadius: 6)
        renk.withAlphaComponent(dolgu).setFill()
        cerceve.fill()
        renk.withAlphaComponent(cizgi).setStroke()
        cerceve.lineWidth = 1
        cerceve.stroke()
    }

    /// Eski ve yeni kutu kenarları da kirlenir; yalnızca değişimin komşuları okunur.
    func blokCerceveleriniKirlet(_ aralik: NSRange) {
        guard let depo = textStorage else { return }
        let bas = max(0, aralik.location - 1)
        let son = min(depo.length, NSMaxRange(aralik) + 1)
        guard son > bas else { return }
        for anahtar in kKutuAnahtarlari {
            for blok in cerceveliBlokAraliklari(NSRange(location: bas, length: son - bas), anahtar: anahtar) {
                if let kare = blokCerceveKaresi(blok, anahtar: anahtar) { setNeedsDisplay(kare.insetBy(dx: -1, dy: -1)) }
            }
        }
    }

    func uyariBasindaSil() -> Bool {
        guard isEditable, let depo = textStorage, selectedRange().length == 0 else { return false }
        let paragraf = paragrafAraligi()
        guard let mevcut = blok(paragraf), mevcut.tur == .uyari,
              selectedRange().location <= paragraf.location + blokIsaretiUzunlugu(depo, konum: paragraf.location) else { return false }
        let eski = depo.attributedSubstring(from: paragraf)
        // Kod bloğu gibi: ara satırda geri silme satırı üsttekine katar (boş satır da olsa);
        // kutu yalnızca bütünüyle boşken ilk satırında, ayrı bir basışla kalkar. Boş ara satırı
        // düz paragrafa çevirmek kutuyu ikiye bölüyordu.
        var tum = NSRange()
        _ = depo.attribute(kUyariKutusuAnahtari, at: paragraf.location, longestEffectiveRange: &tum,
                           in: NSRange(location: 0, length: depo.length))
        if paragraf.location <= tum.location {
            let kutuBos = kodBloguGovdesi(depo.attributedSubstring(from: tum)).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            if kutuBos, !geriSilmeTekrari {
                let sonu = (depo.string as NSString).substring(with: tum).hasSuffix("\n") ? "\n" : ""
                blokDuzenle(tum, yeni: NSAttributedString(string: sonu),
                            secim: NSRange(location: tum.location, length: 0), yazim: [:])
            }
            return true
        }
        guard paragraf.location > 0,
              depo.attribute(kUyariKutusuAnahtari, at: paragraf.location - 1, effectiveRange: nil) as? String == mevcut.uyariKimligi else { return true }
        let onceki = depo.mutableString.paragraphRange(for: NSRange(location: paragraf.location - 1, length: 0))
        guard let oncekiBlok = blok(onceki) else { return true }
        let kapsam = NSUnionRange(onceki, paragraf)
        let yeni = NSMutableAttributedString(attributedString: depo.attributedSubstring(from: kapsam))
        let oncekiGovdeSonu = (depo.mutableString.substring(with: onceki).trimmingCharacters(in: .newlines) as NSString).length
        let silinecek = NSRange(location: oncekiGovdeSonu, length: onceki.length - oncekiGovdeSonu + blokIsaretiUzunlugu(eski))
        yeni.deleteCharacters(in: silinecek)
        blokBiciminiUygula(oncekiBlok, metne: yeni, aralik: NSRange(location: 0, length: yeni.length))
        blokDuzenle(kapsam, yeni: yeni, secim: NSRange(location: onceki.location + oncekiGovdeSonu, length: 0), yazim: oncekiBlok.oznitelikler)
        return true
    }

    /// Yerel silme/kesme kutunun başını kaldırabilir; yalnızca değişen ve komşu paragraf denetlenir.
    func uyariSinirlariniGuncelle(_ depo: NSTextStorage, aralik: NSRange) {
        guard depo.length > 0 else { return }
        let ns = depo.mutableString
        let kapsam = ns.paragraphRange(for: NSIntersectionRange(aralik, NSRange(location: 0, length: depo.length)))
        var son = NSMaxRange(kapsam)
        // Komşunun tüm metnini ancak kutu başı/devamı gerçekten değişecekse ölç.
        if son < depo.length, let sonraki = MetinBlogu(oznitelik: depo.attribute(kMetinBloguAnahtari, at: son, effectiveRange: nil)),
           sonraki.tur == .uyari {
            let devam = son > 0 && depo.attribute(kUyariKutusuAnahtari, at: son - 1, effectiveRange: nil) as? String == sonraki.uyariKimligi
            if sonraki.devam != devam { son = NSMaxRange(ns.paragraphRange(for: NSRange(location: son, length: 0))) }
        }
        var konum = kapsam.location
        while konum < son {
            let paragraf = ns.paragraphRange(for: NSRange(location: konum, length: 0))
            // Baş/devam bilgisi kayıtta korunur; görsel girinti ikisinde de aynıdır.
            if var blok = MetinBlogu(oznitelik: depo.attribute(kMetinBloguAnahtari, at: konum, effectiveRange: nil)), blok.tur == .uyari {
                let devam = konum > 0 && depo.attribute(kUyariKutusuAnahtari, at: konum - 1, effectiveRange: nil) as? String == blok.uyariKimligi
                if blok.devam != devam {
                    blok.devam = devam
                    blok.kaynakOnEk = nil
                    depo.addAttributes(blok.oznitelikler, range: paragraf)
                }
            }
            konum = max(NSMaxRange(paragraf), konum + 1)
        }
    }

    /// Kutunun ortasından başlayan seçim "> metin" olarak çıkıp düz alıntıya dönüşüyordu;
    /// ilk satır kutu başlığı alır, kopya yapıştırılınca kutu olarak kalır.
    func uyariDevaminiBasaCevir(_ parca: NSMutableAttributedString, konum: Int = 0) {
        guard konum < parca.length, parca.attribute(kBlokIsaretiAnahtari, at: konum, effectiveRange: nil) != nil,
              var blok = MetinBlogu(oznitelik: parca.attribute(kMetinBloguAnahtari, at: konum, effectiveRange: nil)),
              blok.tur == .uyari, blok.devam else { return }
        blok.devam = false
        blok.kaynakOnEk = nil
        let uzunluk = blokIsaretiUzunlugu(parca, konum: konum)
        let paragraf = parca.mutableString.paragraphRange(for: NSRange(location: konum, length: 0))
        let isaret = blokIsaretiniUret(blok)
        parca.replaceCharacters(in: NSRange(location: konum, length: uzunluk), with: isaret)
        blokBiciminiUygula(blok, metne: parca, aralik: NSRange(location: konum, length: paragraf.length - uzunluk + isaret.length))
    }

    /// Kutuya yapıştırılan içerik bu kutunun satırları olur: içinde ikinci kutu, alıntı, liste
    /// ya da kod doğmaz. Yabancı kimlikli kutu satırları kutuyu bölüyor, aralarda işaretsiz
    /// (küçük yazılı) boş satırlar kalıyordu. Gelen işaretler atılır; her yeni satır bu
    /// kutunun devam işaretini alır. Tam satır içerik satır ortasına gelirse yeni satırdan başlar.
    func kutuyaKat(_ icerik: NSMutableAttributedString, kutu: MetinBlogu, satirBasinda: Bool, ardindanSatirSonu: Bool) {
        // Satır sonuyla biten düz parça da tam satırdır (kutu içinden kopyalanan satırlar işaretsiz gelir).
        let tamSatir = icerik.length > 0 && (icerik.attribute(kBlokIsaretiAnahtari, at: 0, effectiveRange: nil) != nil
            || icerik.string.hasSuffix("\n"))
        var silinecek: [NSRange] = []
        icerik.enumerateAttributes(in: NSRange(location: 0, length: icerik.length)) { o, alt, _ in
            if o[kBlokIsaretiAnahtari] as? Bool == true || o[kBosKodSatiriAnahtari] as? Bool == true { silinecek.append(alt) }
        }
        for alt in silinecek.reversed() { icerik.deleteCharacters(in: alt) }
        if tamSatir, !satirBasinda { icerik.insert(NSAttributedString(string: "\n"), at: 0) }
        if ardindanSatirSonu, icerik.string.hasSuffix("\n") { icerik.deleteCharacters(in: NSRange(location: icerik.length - 1, length: 1)) }
        let tumu = NSRange(location: 0, length: icerik.length)
        guard tumu.length > 0 else { return }
        blokBiciminiKaldir(icerik)
        for anahtar in [kKodBloguAnahtari, kKodBloguDiliAnahtari] { icerik.removeAttribute(anahtar, range: tumu) }
        var devam = kutu
        devam.devam = true
        devam.kaynakOnEk = nil
        blokBiciminiUygula(devam, metne: icerik, aralik: tumu)
        let ns = icerik.mutableString
        for konum in stride(from: ns.length - 1, through: 0, by: -1) where ns.character(at: konum) == 10 {
            icerik.insert(blokIsaretiniUret(devam), at: konum + 1)
        }
    }

    func uyariRenkMenusu() -> NSMenu {
        let menu = NSMenu(title: "Uyarı kutusu")
        let mevcut = blok(paragrafAraligi())?.renk
        for renk in kUyariRenkTanimlari.map(\.ad) {
            let oge = menu.addItem(withTitle: renk.capitalized(with: Locale(identifier: "tr_TR")),
                                   action: #selector(uyariRenginiSec(_:)), keyEquivalent: "")
            oge.target = self
            oge.representedObject = renk
            oge.state = mevcut == renk ? .on : .off
        }
        return menu
    }

    @objc private func uyariRenginiSec(_ sender: NSMenuItem) {
        guard let renk = sender.representedObject as? String else { return }
        uyariKutusuDegistir(renk: renk)
    }

    func uyariKutusuDegistir(emoji: String? = nil, renk: String? = nil) {
        guard let depo = textStorage, let mevcut = blok(paragrafAraligi()), mevcut.tur == .uyari else { return }
        var kapsam = NSRange()
        _ = depo.attribute(kUyariKutusuAnahtari, at: paragrafAraligi().location,
                           longestEffectiveRange: &kapsam, in: NSRange(location: 0, length: depo.length))
        let yeni = NSMutableAttributedString(attributedString: depo.attributedSubstring(from: kapsam))
        var konum = 0
        var secim = selectedRange()
        while konum < yeni.length {
            var paragraf = yeni.mutableString.paragraphRange(for: NSRange(location: konum, length: 0))
            guard var blok = MetinBlogu(oznitelik: yeni.attribute(kMetinBloguAnahtari, at: konum, effectiveRange: nil)) else { break }
            if let emoji { blok.emoji = emoji }
            if let renk { blok.renk = renk }
            blok.kaynakOnEk = nil
            let uzunluk = blokIsaretiUzunlugu(yeni, konum: konum)
            let isaret = blokIsaretiniUret(blok)
            yeni.replaceCharacters(in: NSRange(location: konum, length: uzunluk), with: isaret)
            let fark = isaret.length - uzunluk
            if secim.location >= kapsam.location + konum + uzunluk { secim.location += fark }
            paragraf.length += fark
            blokBiciminiUygula(blok, metne: yeni, aralik: paragraf)
            konum = max(NSMaxRange(paragraf), konum + 1)
        }
        blokDuzenle(kapsam, yeni: yeni, secim: secim, yazim: typingAttributes)
        blokYaziminiGuncelle()
    }
}
