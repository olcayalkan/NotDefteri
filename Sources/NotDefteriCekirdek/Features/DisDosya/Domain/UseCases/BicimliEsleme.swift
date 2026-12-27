import Foundation

private struct ObekAnahtari: Hashable {
    let ozet: Int
    let ozet2: Int
    let uzunluk: Int
}

private struct Obek {
    let aralik: NSRange
    let anahtar: ObekAnahtari
}

private struct BelgeObegi {
    let aralik: NSRange
    let kaynakAralik: NSRange
    let anahtar: ObekAnahtari
}

private struct Pencere {
    let asilBas: Int
    let asilSon: Int
    let belgeBas: Int
    let belgeSon: Int
    let yeniBas: Int
    let yeniSon: Int
}

private struct HamPencere {
    var aBas: Int
    var aSon: Int
    var bBas: Int
    var bSon: Int
}

/// String karması NFC ile NFD'yi eşit sayar; yalnız kodlaması değişen harf "değişmedi" sanılıp kaybolurdu.
private func metniOzetle(_ metin: String, _ h: inout Hasher) {
    var metin = metin
    metin.withUTF8 { h.combine(bytes: UnsafeRawBufferPointer($0)) }
    h.combine(metin.utf8.count)
}

private func oznitelikDegeriniOzetle(_ deger: Any, anahtar: NSAttributedString.Key, _ h: inout Hasher) {
    if anahtar == kMarkdownKaynakAnahtari, let kaynak = MarkdownKaynagi(oznitelik: deger) {
        h.combine(10)
        metniOzetle(kaynak.metin, &h)
        metniOzetle(kaynak.kanonik, &h)
        return
    }
    if let metin = deger as? String {
        h.combine(1); metniOzetle(metin, &h)
    } else if let url = deger as? URL {
        h.combine(2); metniOzetle(url.absoluteString, &h)
    } else if let sozluk = deger as? [String: Any] {
        h.combine(3); h.combine(sozluk.count)
        for k in sozluk.keys.sorted() {
            metniOzetle(k, &h)
            oznitelikDegeriniOzetle(sozluk[k]!, anahtar: anahtar, &h)
        }
    } else if let dizi = deger as? [Any] {
        h.combine(4); h.combine(dizi.count)
        for x in dizi { oznitelikDegeriniOzetle(x, anahtar: anahtar, &h) }
    } else if let b = deger as? Bool {
        h.combine(5); h.combine(b)
    } else if let i = deger as? Int {
        h.combine(6); h.combine(i)
    } else if let d = deger as? Double {
        h.combine(7); h.combine(d)
    } else if let sayi = deger as? NSNumber {
        h.combine(8); h.combine(sayi.stringValue)
    } else {
        h.combine(9); h.combine(String(reflecting: deger))
    }
}

/// Öbeğin metnini ve özniteliklerini tek `enumerateAttributes` geçişinde özetler.
private func obekAnahtari(_ metin: NSAttributedString, _ ns: NSString, _ aralik: NSRange) -> ObekAnahtari {
    var h1 = Hasher()
    var h2 = Hasher()
    h1.combine(0x4F42_454B_31)
    h2.combine(0x4F42_454B_32)
    h1.combine(aralik.length)
    h2.combine(aralik.length)
    if aralik.length > 0 {
        metin.enumerateAttributes(in: aralik, options: []) { oznitelikler, alt, _ in
            let parca = ns.substring(with: alt)
            metniOzetle(parca, &h1); metniOzetle(parca, &h2)
            h1.combine(alt.length); h2.combine(alt.length)
            for anahtar in oznitelikler.keys.sorted(by: { $0.rawValue < $1.rawValue }) {
                h1.combine(anahtar.rawValue); h2.combine(anahtar.rawValue)
                let deger = oznitelikler[anahtar]!
                oznitelikDegeriniOzetle(deger, anahtar: anahtar, &h1)
                oznitelikDegeriniOzetle(deger, anahtar: anahtar, &h2)
            }
        }
    }
    return ObekAnahtari(ozet: h1.finalize(), ozet2: h2.finalize(), uzunluk: aralik.length)
}

private func paragrafSiniriVarMi(_ metin: NSAttributedString, _ paragraf: NSRange) -> Bool {
    let konum = paragraf.location
    if metin.attribute(kKodBloguAnahtari, at: konum, effectiveRange: nil) != nil { return false }
    if metin.attribute(kTabloGorselAnahtari, at: konum, effectiveRange: nil) != nil { return false }
    if metin.attribute(kTabloModeliAnahtari, at: konum, effectiveRange: nil) != nil { return false }
    if let blok = MetinBlogu(oznitelik: metin.attribute(kMetinBloguAnahtari, at: konum, effectiveRange: nil)),
       blok.tur == .uyari || blok.tur == .alinti { return false }
    return true
}

private func obeklereAyir(_ metin: NSAttributedString) -> [Obek] {
    let ns = metin.string as NSString
    guard ns.length > 0 else { return [] }
    var sonuc: [Obek] = []
    var bas = 0
    var konum = 0
    while konum < ns.length {
        let paragraf = ns.paragraphRange(for: NSRange(location: konum, length: 0))
        let son = NSMaxRange(paragraf)
        if son <= konum { break }
        if paragrafSiniriVarMi(metin, paragraf) {
            let aralik = NSRange(location: bas, length: son - bas)
            sonuc.append(Obek(aralik: aralik, anahtar: obekAnahtari(metin, ns, aralik)))
            bas = son
        }
        konum = son
    }
    if bas < ns.length {
        let aralik = NSRange(location: bas, length: ns.length - bas)
        sonuc.append(Obek(aralik: aralik, anahtar: obekAnahtari(metin, ns, aralik)))
    }
    return sonuc
}

/// Markdown dosyası biçimli görünümde düzenlenirken dosyanın dokunulmayan yazımını korur.
package final class BicimliEsleme {
    package let ustbilgi: SayfaUstbilgisi
    package let belge: NSAttributedString
    package lazy var taban: String = BicimliEsleme.kanonik(belge, ustbilgi: ustbilgi)
    package private(set) var sonYol: String = ""

    private let belgeSahibi: NSMutableAttributedString
    private let asil: String
    private let asilUzunluk: Int
    private let klasor: URL
    private let hamUstbilgi: String
    private let govdeBas: Int
    private let belgeObekleri: [BelgeObegi]
    private let hizliYol: Bool

    package init(asil: String, klasor: URL) {
        self.asil = asil
        let (bilgi, govde) = sayfaUstbilgisiniAyir(asil)
        self.ustbilgi = bilgi
        self.klasor = klasor
        self.hamUstbilgi = bilgi.kaynak

        let (cozulen, sinirlar) = markdownuParcaliAyristir(govde, taban: klasor)
        self.belgeSahibi = cozulen
        self.belge = cozulen

        let asilNS = asil as NSString
        let govdeNS = govde as NSString
        let bas = asilNS.length - govdeNS.length
        self.asilUzunluk = asilNS.length
        self.govdeBas = bas
        let onekGecerli = bas >= 0
            && (hamUstbilgi as NSString).length == bas
            && asilNS.substring(to: max(0, min(bas, asilNS.length))).utf8.elementsEqual(hamUstbilgi.utf8)
        let sinirGecerli: Bool
        if govdeNS.length == 0 {
            sinirGecerli = cozulen.length == 0 && sinirlar.isEmpty
        } else if let son = sinirlar.last {
            sinirGecerli = son.kaynak == govdeNS.length && son.belge == cozulen.length
        } else {
            sinirGecerli = false
        }
        var obekler: [BelgeObegi] = []
        var obekGecerli = true
        if onekGecerli, sinirGecerli {
            var parcaSonu: [Int: Int] = [:]
            parcaSonu.reserveCapacity(sinirlar.count)
            for sinir in sinirlar { parcaSonu[sinir.belge] = sinir.kaynak }
            let ns = cozulen.string as NSString
            var basDoc = 0
            var basKaynak = 0
            var konum = 0
            while konum < ns.length {
                let paragraf = ns.paragraphRange(for: NSRange(location: konum, length: 0))
                let son = NSMaxRange(paragraf)
                if son <= konum { break }
                if paragrafSiniriVarMi(cozulen, paragraf), let kaynakSon = parcaSonu[son] {
                    let aralik = NSRange(location: basDoc, length: son - basDoc)
                    let kAralik = NSRange(location: bas + basKaynak, length: kaynakSon - basKaynak)
                    obekler.append(BelgeObegi(aralik: aralik, kaynakAralik: kAralik,
                                              anahtar: obekAnahtari(cozulen, ns, aralik)))
                    basDoc = son
                    basKaynak = kaynakSon
                }
                konum = son
            }
            if basDoc < ns.length {
                let aralik = NSRange(location: basDoc, length: ns.length - basDoc)
                let kAralik = NSRange(location: bas + basKaynak, length: govdeNS.length - basKaynak)
                obekler.append(BelgeObegi(aralik: aralik, kaynakAralik: kAralik,
                                          anahtar: obekAnahtari(cozulen, ns, aralik)))
                basDoc = ns.length
                basKaynak = govdeNS.length
            }
            if govdeNS.length == 0 {
                obekGecerli = obekler.isEmpty
            } else if let ilk = obekler.first, let son = obekler.last {
                obekGecerli = ilk.aralik.location == 0 && ilk.kaynakAralik.location == bas
                    && NSMaxRange(son.aralik) == ns.length
                    && NSMaxRange(son.kaynakAralik) == asilNS.length
                    && basKaynak == govdeNS.length
            } else {
                obekGecerli = false
            }
        } else {
            obekGecerli = false
        }
        self.belgeObekleri = obekler
        self.hizliYol = onekGecerli && sinirGecerli && obekGecerli
    }

    deinit {
        belgeSahibi.deleteCharacters(in: NSRange(location: 0, length: belgeSahibi.length))
    }

    private static func ustbilgiVeGovde(_ ust: String, _ govde: String) -> String {
        let ayirac = !ust.isEmpty && !govde.isEmpty && !ust.hasSuffix("\n") && !ust.hasSuffix("\r") ? "\n" : ""
        return ust + ayirac + govde
    }

    private static func kanonikGovdeIsle(_ kopya: NSMutableAttributedString) -> String {
        let tum = NSRange(location: 0, length: kopya.length)
        kopya.removeAttribute(kMarkdownKaynakAnahtari, range: tum)
        if kopya.length > 0 {
            var duzeltilecek: [(NSRange, [String: Any])] = []
            kopya.enumerateAttribute(kMetinBloguAnahtari, in: tum, options: []) { deger, aralik, _ in
                guard var blok = MetinBlogu(oznitelik: deger), blok.kaynakOnEk != nil else { return }
                blok.kaynakOnEk = nil
                duzeltilecek.append((aralik, blok.anlamsalDeger))
            }
            for (aralik, deger) in duzeltilecek {
                kopya.addAttribute(kMetinBloguAnahtari, value: deger, range: aralik)
            }
        }
        return markdownMetniUret(kopya)
    }

    private static func kanonikGovde(_ belge: NSAttributedString) -> String {
        gecici(NSMutableAttributedString(attributedString: belge)) { kanonikGovdeIsle($0) }
    }

    /// Kaynak yazılışı olmadan üretim: taban ile yeninin farkı yalnızca kullanıcının değişikliğidir.
    private static func kanonik(_ belge: NSAttributedString, ustbilgi: SayfaUstbilgisi) -> String {
        let govde = kanonikGovde(belge)
        return ustbilgiVeGovde(ustbilgi.markdown, govde)
    }

    private func kanonikMetin(_ metin: String) -> String {
        let (bilgi, govde) = sayfaUstbilgisiniAyir(metin)
        let (cozulen, _) = markdownuParcaliAyristir(govde, taban: klasor)
        let govdeKanoni = gecici(cozulen) { BicimliEsleme.kanonikGovdeIsle($0) }
        return BicimliEsleme.ustbilgiVeGovde(bilgi.markdown, govdeKanoni)
    }

    private func kanonikGovdeMetni(_ metin: String) -> String {
        let (cozulen, _) = markdownuParcaliAyristir(metin, taban: klasor)
        return gecici(cozulen) { BicimliEsleme.kanonikGovdeIsle($0) }
    }

    private func ayniBayt(_ a: String, _ b: String) -> Bool {
        a.utf8.elementsEqual(b.utf8)
    }

    private func asilDilimi(_ bas: Int, _ son: Int) -> String {
        guard bas < son else { return "" }
        return (asil as NSString).substring(with: NSRange(location: bas, length: son - bas))
    }

    private func belgeDocSinir(_ index: Int) -> Int {
        if index <= 0 { return 0 }
        if index >= belgeObekleri.count { return belge.length }
        return belgeObekleri[index].aralik.location
    }

    private func belgeKaynakSinir(_ index: Int) -> Int {
        if index <= 0 { return govdeBas }
        if index >= belgeObekleri.count { return asilUzunluk }
        return belgeObekleri[index].kaynakAralik.location
    }

    private func yeniSinir(_ index: Int, _ obekler: [Obek]) -> Int {
        if index <= 0 { return 0 }
        if index >= obekler.count { return obekler.last.map { NSMaxRange($0.aralik) } ?? 0 }
        return obekler[index].aralik.location
    }

    private static func yolDegeri(_ yol: String) -> Int {
        switch yol {
        case "asil": return 0
        case "karakter": return 1
        case "satir": return 2
        case "olaganSatir": return 3
        default: return 4
        }
    }

    private func pencereyiBirlestir(asilPencere: String, belgeAralik: NSRange,
                                    yeni: NSAttributedString, yeniAralik: NSRange) -> (String, String) {
        gecici(kopya(belgeSahibi, aralik: belgeAralik)) { belgeKopya in
            gecici(kopya(yeni, aralik: yeniAralik)) { yeniKopya in
                let tabanPencere = BicimliEsleme.kanonikGovde(belgeKopya)
                let N = BicimliEsleme.kanonikGovde(yeniKopya)
                if ayniBayt(N, tabanPencere) { return (asilPencere, "asil") }
                let N2 = kanonikGovdeMetni(N)
                func dogru(_ m: String) -> Bool {
                    let k = kanonikGovdeMetni(m)
                    return ayniBayt(k, N) || ayniBayt(k, N2)
                }
                for (yol, incelik) in [("karakter", BirlestirmeInceligi.karakter),
                                       ("satir", BirlestirmeInceligi.satir)] {
                    let M = ucYonluBirlestir(asil: asilPencere, taban: tabanPencere,
                                             yeni: N, incelik: incelik)
                    if dogru(M) { return (M, yol) }
                }
                let S = markdownMetniUret(yeniKopya)
                let S0 = markdownMetniUret(belgeKopya)
                let M = ucYonluBirlestir(asil: asilPencere, taban: S0, yeni: S, incelik: .satir)
                if dogru(M) { return (M, "olaganSatir") }
                return (S, "olagan")
            }
        }
    }

    package func kaydedilecek(_ yeni: NSAttributedString, ustbilgi: SayfaUstbilgisi) -> String {
        let yeniUst = ustbilgi.markdown
        let ustAyni = ayniBayt(yeniUst, self.ustbilgi.markdown)
        guard hizliYol else {
            return tamBelgeYolu(yeni, ustbilgi: ustbilgi)
        }
        let yeniObekleri = obeklereAyir(yeni)
        let eslesen = eslesmeler(belgeObekleri.map(\.anahtar), yeniObekleri.map(\.anahtar))
        var pencereler: [Pencere] = []
        let hamlar = pencereleriHamKur(asilSayisi: belgeObekleri.count,
                                       yeniSayisi: yeniObekleri.count, eslesen: eslesen)
        for p in hamlar {
            pencereler.append(Pencere(asilBas: belgeKaynakSinir(p.aBas),
                                      asilSon: belgeKaynakSinir(p.aSon),
                                      belgeBas: belgeDocSinir(p.aBas),
                                      belgeSon: belgeDocSinir(p.aSon),
                                      yeniBas: yeniSinir(p.bBas, yeniObekleri),
                                      yeniSon: yeniSinir(p.bSon, yeniObekleri)))
        }
        if pencereler.isEmpty {
            if ustAyni {
                sonYol = "asil"
                return asil
            }
            let govde = asilDilimi(govdeBas, asilUzunluk)
            sonYol = "asil"
            return BicimliEsleme.ustbilgiVeGovde(yeniUst, govde)
        }
        var parcalar: [String] = []
        var imlec = govdeBas
        var enKotuYol = "asil"
        var enKotuDeger = 0
        for pencere in pencereler {
            if pencere.asilBas > imlec { parcalar.append(asilDilimi(imlec, pencere.asilBas)) }
            let asilPencere = asilDilimi(pencere.asilBas, pencere.asilSon)
            let belgeAralik = NSRange(location: pencere.belgeBas, length: pencere.belgeSon - pencere.belgeBas)
            let yeniAralik = NSRange(location: pencere.yeniBas, length: pencere.yeniSon - pencere.yeniBas)
            let (sonuc, yol) = pencereyiBirlestir(asilPencere: asilPencere,
                                                  belgeAralik: belgeAralik,
                                                  yeni: yeni, yeniAralik: yeniAralik)
            parcalar.append(sonuc)
            imlec = pencere.asilSon
            let deger = BicimliEsleme.yolDegeri(yol)
            if deger > enKotuDeger { enKotuDeger = deger; enKotuYol = yol }
        }
        if imlec < asilUzunluk { parcalar.append(asilDilimi(imlec, asilUzunluk)) }
        let govde = parcalar.joined()
        sonYol = enKotuYol
        if ustAyni { return hamUstbilgi + govde }
        return BicimliEsleme.ustbilgiVeGovde(yeniUst, govde)
    }

    private func pencereleriHamKur(asilSayisi: Int, yeniSayisi: Int,
                                   eslesen: [(eski: Int, yeni: Int)]) -> [HamPencere] {
        var hamlar: [HamPencere] = []
        func ekle(_ aBas: Int, _ aSon: Int, _ bBas: Int, _ bSon: Int) {
            let a0 = aBas > 0 ? aBas - 1 : 0
            let a1 = aSon < asilSayisi ? aSon + 1 : asilSayisi
            let b0 = bBas > 0 ? bBas - 1 : 0
            let b1 = bSon < yeniSayisi ? bSon + 1 : yeniSayisi
            hamlar.append(HamPencere(aBas: a0, aSon: a1, bBas: b0, bSon: b1))
        }
        var pa = 0, pb = 0
        for eslesme in eslesen {
            if pa < eslesme.eski || pb < eslesme.yeni {
                ekle(pa, eslesme.eski, pb, eslesme.yeni)
            }
            pa = eslesme.eski + 1
            pb = eslesme.yeni + 1
        }
        if pa < asilSayisi || pb < yeniSayisi {
            ekle(pa, asilSayisi, pb, yeniSayisi)
        }
        guard !hamlar.isEmpty else { return [] }
        var birlesik: [HamPencere] = []
        for ham in hamlar {
            if var son = birlesik.last, ham.aBas < son.aSon || ham.bBas < son.bSon {
                son.aBas = min(son.aBas, ham.aBas)
                son.aSon = max(son.aSon, ham.aSon)
                son.bBas = min(son.bBas, ham.bBas)
                son.bSon = max(son.bSon, ham.bSon)
                birlesik[birlesik.count - 1] = son
            } else {
                birlesik.append(ham)
            }
        }
        return birlesik
    }

    private func tamBelgeYolu(_ yeni: NSAttributedString, ustbilgi: SayfaUstbilgisi) -> String {
        let N = BicimliEsleme.kanonik(yeni, ustbilgi: ustbilgi)
        if ayniBayt(N, taban) {
            sonYol = "asil"
            return asil
        }
        // Çeviricinin gidiş-dönüşte kendi çıktısını değiştirdiği yazımlarda N'nin çözülmüş hâli esastır.
        let N2 = kanonikMetin(N)
        func dogru(_ m: String) -> Bool {
            let k = kanonikMetin(m)
            return ayniBayt(k, N) || ayniBayt(k, N2)
        }
        for (yol, incelik) in [("karakter", BirlestirmeInceligi.karakter),
                               ("satir", BirlestirmeInceligi.satir)] {
            let M = ucYonluBirlestir(asil: asil, taban: taban, yeni: N, incelik: incelik)
            if dogru(M) {
                sonYol = yol
                return M
            }
        }
        let S = sayfaMarkdownunuUret(yeni, ustbilgi: ustbilgi)
        let S0 = sayfaMarkdownunuUret(belge, ustbilgi: ustbilgi)
        let M = ucYonluBirlestir(asil: asil, taban: S0, yeni: S, incelik: .satir)
        if dogru(M) {
            sonYol = "olaganSatir"
            return M
        }
        // Kullanıcının yazdığı kaybolmasındansa yazım biçiminin yenilenmesi yeğdir.
        sonYol = "olagan"
        return S
    }
}
