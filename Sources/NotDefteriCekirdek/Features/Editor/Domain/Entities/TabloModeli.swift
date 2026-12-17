import Foundation

/// Hücre düzenlemesi yalnızca ilgili kaynak aralığını değiştirir; hizalama, diğer
/// hücrelerin Markdown yazılışı ve satır sonları aynen korunur. Satır sıfır başlıktır.
package struct TabloModeli {
    /// Hücreye yazılırken `<br>` olan satır ayraçları.
    package static let satirAyraclari: Set<UnicodeScalar> = ["\n", "\u{000B}", "\u{000C}", "\r",
                                                             "\u{0085}", "\u{2028}", "\u{2029}"]

    private var kaynak: String
    private var araliklar: [[NSRange]]
    /// Görselin sığdırılacağı en çok karakter sütunu. Model kendi sınırını taşır ki
    /// görsel metin ile `gorsel().metin` her zaman aynı sarımı üretsin.
    package private(set) var enCokKarakterSutunu: Int?

    package init?(markdown: String, enCokKarakterSutunu: Int? = nil) {
        let ns = markdown as NSString
        var satirlar: [String] = [], konumlar: [Int] = []
        var konum = 0
        while konum < ns.length {
            let aralik = ns.lineRange(for: NSRange(location: konum, length: 0))
            satirlar.append(ns.substring(with: aralik)); konumlar.append(konum)
            konum = NSMaxRange(aralik)
        }
        guard satirlar.count >= 3,
              let baslik = Self.hucreAraliklari(satirlar[0]),
              baslik.count >= 2, tabloAyiracSatiriMi(satirlar[1], sutun: baslik.count) else { return nil }
        var sonuc: [[NSRange]] = []
        for satir in satirlar.indices where satir != 1 {
            guard let hucreler = Self.hucreAraliklari(satirlar[satir]), hucreler.count == baslik.count else { return nil }
            sonuc.append(hucreler.map { NSRange(location: $0.location + konumlar[satir], length: $0.length) })
        }
        kaynak = markdown; araliklar = sonuc; self.enCokKarakterSutunu = enCokKarakterSutunu
    }

    package init?(oznitelik: Any?) {
        guard let sozluk = oznitelik as? [String: String], let markdown = sozluk["markdown"] else { return nil }
        let sinir = sozluk["enCokKarakterSutunu"].flatMap(Int.init).flatMap { $0 > 0 ? $0 : nil }
        self.init(markdown: markdown, enCokKarakterSutunu: sinir)
    }

    package var oznitelikDegeri: [String: String] {
        var sonuc = ["markdown": kaynak]
        if let enCokKarakterSutunu { sonuc["enCokKarakterSutunu"] = String(enCokKarakterSutunu) }
        return sonuc
    }
    package var satirSayisi: Int { araliklar.count }
    package var sutunSayisi: Int { araliklar.first?.count ?? 0 }
    package func markdown() -> String { kaynak }

    /// Aynı hücre kaynağını koruyup yalnızca görsel sınırı değiştirir.
    package func sinirlayarak(_ sinir: Int?) -> TabloModeli {
        var kopya = self
        kopya.enCokKarakterSutunu = sinir
        return kopya
    }

    package func hucre(satir: Int, sutun: Int) -> String? {
        guard araliklar.indices.contains(satir), araliklar[satir].indices.contains(sutun) else { return nil }
        return Self.coz((kaynak as NSString).substring(with: araliklar[satir][sutun]))
    }

    /// Gerçek boru ve ters eğik çizgi kaçışlanır. Dönüşüm birleşik karakterlere
    /// bakmadan skaler skaler tek geçişte yapılır: CRLF tek `<br>` olur,
    /// LF/VT/FF/CR/U+0085/U+2028/U+2029 her biri bir `<br>` olur ve hucre() bunu
    /// tekrar yeni satır olarak döndürür. Diğer satır içi Markdown ham metin kalır.
    /// Mevcut `<br>` de editörde yeni satır olarak gösterilir.
    /// GFM hücre kenarındaki boşluk/tabı yok sayar; bunlar kaynak paddingine
    /// eklenmez. Yerel hücre editörü yazım sürerken sondaki boşluğu koruyabilir.
    package mutating func hucreyiGuncelle(satir: Int, sutun: Int, metin: String) -> Bool {
        guard let eski = hucre(satir: satir, sutun: sutun) else { return false }
        let temiz = metin.trimmingCharacters(in: .whitespaces)
        if eski == temiz { return true }
        let kaynakSkalerler = Array(temiz.unicodeScalars)
        var yeniSkalerler: [UnicodeScalar] = []
        yeniSkalerler.reserveCapacity(kaynakSkalerler.count)
        var indis = 0
        while indis < kaynakSkalerler.count {
            let skaler = kaynakSkalerler[indis]
            if skaler == "\r" {
                yeniSkalerler.append(contentsOf: "<br>".unicodeScalars)
                if indis + 1 < kaynakSkalerler.count, kaynakSkalerler[indis + 1] == "\n" { indis += 1 }
            } else if Self.satirAyraclari.contains(skaler) {
                yeniSkalerler.append(contentsOf: "<br>".unicodeScalars)
            } else if skaler == "\\" {
                yeniSkalerler.append("\\"); yeniSkalerler.append("\\")
            } else if skaler == "|" {
                yeniSkalerler.append("\\"); yeniSkalerler.append("|")
            } else {
                yeniSkalerler.append(skaler)
            }
            indis += 1
        }
        let yeni = String(String.UnicodeScalarView(yeniSkalerler))
        let duzenlenen = (kaynak as NSString).replacingCharacters(in: araliklar[satir][sutun], with: yeni)
        guard var model = Self(markdown: duzenlenen) else { return false }
        // Pencere boyutu değişmediyse düzenleme sonrası görsel aynı sınırla sarılmalı.
        model.enCokKarakterSutunu = enCokKarakterSutunu
        self = model
        return true
    }

    private var gorunenHucreler: [[String]] {
        araliklar.indices.map { satir in
            araliklar[satir].indices.map { sutun in
                (hucre(satir: satir, sutun: sutun) ?? "").trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "\n", with: "<br>", options: .literal)
            }
        }
    }

    package func gorsel() -> TabloGorsel {
        let hucreler = gorunenHucreler
        return tabloGorunumunuUret(baslik: hucreler[0], govde: Array(hucreler.dropFirst()),
                                   enCokKarakterSutunu: enCokKarakterSutunu)
    }

    /// Hücrenin görsel parçaları (sarılmışsa birden çok). Parçalar mantıksal satırın tüm
    /// görsel satırları için vardır; kısa hücrede sonraki parçalar boş yer tutucudur.
    package func hucreParcalari(satir: Int, sutun: Int) -> [TabloHucreParcasi]? {
        guard araliklar.indices.contains(satir), araliklar[satir].indices.contains(sutun) else { return nil }
        let gorsel = gorsel()
        guard gorsel.hucreParcalari.indices.contains(satir), gorsel.hucreParcalari[satir].indices.contains(sutun) else { return nil }
        return gorsel.hucreParcalari[satir][sutun]
    }

    /// Görsel içindeki hücre içeriğinin ilk parçasının UTF-16 aralığı; sınır/padding içermez.
    /// Hücredeki gerçek `│` karakterleri yapısal ayıraç olarak kullanılmaz.
    package func hucreAraligi(satir: Int, sutun: Int) -> NSRange? {
        hucreParcalari(satir: satir, sutun: sutun)?.first?.gorselAralik
    }

    /// Görsel konumunun ait olduğu hücre parçası ve hücrenin görünen metnindeki (UTF-16)
    /// konumu. Çerçeve satırlarında ve görsel dışında `nil`; hücre içi dolgu, parçanın
    /// kaynak sonuna, ayırıcı üstü konum önceki parçanın sonuna eşlenir.
    package func hucreKonumu(gorselKonumu: Int) -> (satir: Int, sutun: Int, parcaIndeksi: Int, gorunenKonumu: Int)? {
        let gorsel = gorsel()
        let ns = gorsel.metin as NSString
        guard gorselKonumu >= 0, gorselKonumu <= ns.length else { return nil }
        if gorselKonumu == ns.length {
            // Görselin tam sonu: son hücrenin son parçasının kaynak sonu.
            guard let sonSatir = gorsel.hucreParcalari.indices.last,
                  let sonSutun = gorsel.hucreParcalari[sonSatir].indices.last,
                  let sonParca = gorsel.hucreParcalari[sonSatir][sonSutun].last else { return nil }
            return (sonSatir, sonSutun, gorsel.hucreParcalari[sonSatir][sonSutun].count - 1,
                    sonParca.kaynakAralik.location + sonParca.kaynakAralik.length)
        }
        let satirAraligi = ns.lineRange(for: NSRange(location: gorselKonumu, length: 0))
        guard ns.substring(with: satirAraligi).hasPrefix("│") else { return nil }
        var satirdakiler: [(satir: Int, sutun: Int, indeks: Int, parca: TabloHucreParcasi)] = []
        for r in gorsel.hucreParcalari.indices {
            for c in gorsel.hucreParcalari[r].indices {
                for (i, parca) in gorsel.hucreParcalari[r][c].enumerated()
                where NSLocationInRange(parca.gorselAralik.location, satirAraligi) {
                    satirdakiler.append((r, c, i, parca))
                }
            }
        }
        satirdakiler.sort { $0.parca.gorselAralik.location < $1.parca.gorselAralik.location }
        for (sira, hucre) in satirdakiler.enumerated() {
            let bas = hucre.parca.gorselAralik.location - 1
            let son = sira + 1 < satirdakiler.count
                ? satirdakiler[sira + 1].parca.gorselAralik.location - 2
                : NSMaxRange(satirAraligi) - 2
            if gorselKonumu >= bas, gorselKonumu < son {
                let ic = min(max(0, gorselKonumu - hucre.parca.gorselAralik.location), hucre.parca.gorselAralik.length)
                return (hucre.satir, hucre.sutun, hucre.indeks, hucre.parca.kaynakAralik.location + ic)
            }
            if gorselKonumu == son {
                return (hucre.satir, hucre.sutun, hucre.indeks,
                        hucre.parca.kaynakAralik.location + hucre.parca.kaynakAralik.length)
            }
        }
        return nil
    }

    /// Hücrenin görünen metni: kırpılmış, satır sonları `<br>` yazılışıyla. Görseldeki
    /// parçaların kaynak aralıkları bu metne göre tutulur.
    package func gorunenMetin(satir: Int, sutun: Int) -> String? {
        gorunenBilgisi(satir: satir, sutun: sutun)?.gorunen
    }

    /// Görünen metin (kırpılmış, `<br>` yazılışı) ile `hucre()` metni arasındaki karşılıklı
    /// konum eşlemesi. `<br>` görünen metinde dört birim, `hucre()` içinde tek satır sonudur.
    private func gorunenBilgisi(satir: Int, sutun: Int) -> (gorunen: String, kirpilmis: String, baslangic: Int)? {
        guard let hucreMetni = hucre(satir: satir, sutun: sutun) else { return nil }
        let ns = hucreMetni as NSString
        let bosluk = CharacterSet.whitespaces
        var bas = 0
        while bas < ns.length, UnicodeScalar(ns.character(at: bas)).map({ bosluk.contains($0) }) ?? false { bas += 1 }
        let kirpilmis = ns.substring(from: bas).trimmingCharacters(in: .whitespaces)
        return (kirpilmis.replacingOccurrences(of: "\n", with: "<br>", options: .literal), kirpilmis, bas)
    }

    /// Görünen metindeki UTF-16 konumunun `hucre()` metnindeki karşılığı.
    package func gorunenKonumdanHucreKonumuna(satir: Int, sutun: Int, konum: Int) -> Int? {
        guard let bilgi = gorunenBilgisi(satir: satir, sutun: sutun) else { return nil }
        let ns = bilgi.gorunen as NSString
        let hedef = min(max(konum, 0), ns.length)
        var g = 0, d = 0
        while g < hedef {
            if g + 4 <= ns.length, ns.character(at: g) == 60, ns.character(at: g + 1) == 98,
               ns.character(at: g + 2) == 114, ns.character(at: g + 3) == 62 {
                if g + 4 > hedef { break } // `<br>` ortası: satır sonundan önce sayılır.
                g += 4; d += 1
            } else { g += 1; d += 1 }
        }
        return bilgi.baslangic + d
    }

    /// `hucre()` metnindeki UTF-16 konumunun görünen metindeki karşılığı.
    package func hucreKonumundanGorunenKonumuna(satir: Int, sutun: Int, konum: Int) -> Int? {
        guard let bilgi = gorunenBilgisi(satir: satir, sutun: sutun) else { return nil }
        let ns = bilgi.kirpilmis as NSString
        let hedef = min(max(konum - bilgi.baslangic, 0), ns.length)
        var d = 0, g = 0
        while d < hedef {
            if ns.character(at: d) == 10 { g += 4; d += 1 } else { g += 1; d += 1 }
        }
        return g
    }

    private static func coz(_ metin: String) -> String {
        let kaynakSkalerler = Array(metin.unicodeScalars)
        var sonucSkalerler: [UnicodeScalar] = []
        sonucSkalerler.reserveCapacity(kaynakSkalerler.count)
        var indis = 0
        while indis < kaynakSkalerler.count {
            let skaler = kaynakSkalerler[indis]
            if skaler == "\\", indis + 1 < kaynakSkalerler.count,
               kaynakSkalerler[indis + 1] == "\\" || kaynakSkalerler[indis + 1] == "|" {
                sonucSkalerler.append(kaynakSkalerler[indis + 1]); indis += 2
            } else {
                sonucSkalerler.append(skaler); indis += 1
            }
        }
        return String(String.UnicodeScalarView(sonucSkalerler))
            .replacingOccurrences(of: "<br>", with: "\n", options: .literal)
    }

    private static func hucreAraliklari(_ satir: String) -> [NSRange]? {
        let ns = satir as NSString
        var bas = 0, son = ns.length
        let bosluk = CharacterSet.whitespacesAndNewlines
        func bosMu(_ i: Int) -> Bool { UnicodeScalar(ns.character(at: i)).map { bosluk.contains($0) } ?? false }
        while bas < son && bosMu(bas) { bas += 1 }
        while son > bas && bosMu(son - 1) { son -= 1 }
        var ayiraclar: [Int] = [], kacis = false
        for i in bas..<son {
            let c = ns.character(at: i)
            if kacis { kacis = false }
            else if c == 92 { kacis = true }
            else if c == 124 { ayiraclar.append(i) }
        }
        guard !ayiraclar.isEmpty else { return nil }
        if ayiraclar.first == bas { bas += 1; ayiraclar.removeFirst() }
        if ayiraclar.last == son - 1 { son -= 1; ayiraclar.removeLast() }
        var sonuc: [NSRange] = [], onceki = bas
        for sinir in ayiraclar + [son] {
            var a = onceki, b = sinir
            while a < b && bosMu(a) { a += 1 }
            while b > a && bosMu(b - 1) { b -= 1 }
            sonuc.append(NSRange(location: a, length: b - a)); onceki = sinir + 1
        }
        return sonuc
    }
}
