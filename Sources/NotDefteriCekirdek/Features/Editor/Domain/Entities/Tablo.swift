import Foundation

/// Markdown tablosunda bir satırın görünümdeki görevi. Değer String tutulur; iki
/// platformun da attributed-string köprülemesinde güvenle taşınır.
package enum TabloSatiriTuru: String {
    case cerceve
    case baslik
    case govde
    case govdeAlternatif
}

/// `/tablo` ile oluşturulan güvenli tablo boyutları. Başlık satırı da satır sayısına dahildir.
package let kTabloEnAzSatir = 2
package let kTabloEnCokSatir = 30
package let kTabloEnAzSutun = 2
package let kTabloEnCokSutun = 12

package func tabloBoyutuGecerliMi(satir: Int, sutun: Int) -> Bool {
    (kTabloEnAzSatir...kTabloEnCokSatir).contains(satir) &&
        (kTabloEnAzSutun...kTabloEnCokSutun).contains(sutun)
}

/// Başlık + ayırıcı + gövde satırlarından oluşan standart GFM Markdown tablosu.
package func tabloMarkdownUret(satir: Int, sutun: Int) -> String? {
    guard tabloBoyutuGecerliMi(satir: satir, sutun: sutun) else { return nil }
    func satirMetni(_ hucreler: [String]) -> String { "| " + hucreler.joined(separator: " | ") + " |\n" }
    var sonuc = satirMetni((1...sutun).map { "Başlık \($0)" })
    sonuc += satirMetni(Array(repeating: "---", count: sutun))
    for _ in 1..<satir { sonuc += satirMetni(Array(repeating: "Hücre", count: sutun)) }
    return sonuc
}

/// Dışarıdan (web, belge) yapıştırılan tablonun hücrelerinden GFM tablosu üretir; ilk satır
/// başlıktır. Kısa satırlar boş hücreyle tamamlanır, hücre içi satır sonu boşluğa döner,
/// `|` kaçışlanır. İki sütundan az ya da tek satırlık içerik tablo sayılmaz: `nil`.
package func disTablodanMarkdownUret(_ satirlar: [[String]]) -> String? {
    let temiz = satirlar.map { satir in
        satir.map { hucre in
            hucre.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }.joined(separator: " ")
                .replacingOccurrences(of: "|", with: "\\|")
        }
    }.filter { satir in satir.contains { !$0.isEmpty } }
    let sutun = temiz.map(\.count).max() ?? 0
    guard temiz.count >= kTabloEnAzSatir, sutun >= kTabloEnAzSutun else { return nil }
    func satirMetni(_ hucreler: [String]) -> String {
        "| " + (hucreler + Array(repeating: "", count: sutun - hucreler.count)).joined(separator: " | ") + " |\n"
    }
    var sonuc = satirMetni(temiz[0])
    sonuc += satirMetni(Array(repeating: "---", count: sutun))
    for satir in temiz.dropFirst() { sonuc += satirMetni(satir) }
    return sonuc
}

/// Dıştaki `|` isteğe bağlıdır. Kaçışlı boru işareti hücreyi bölmez.
package func tabloHucreleri(_ satir: String) -> [String]? {
    let temiz = satir.trimmingCharacters(in: .whitespacesAndNewlines)
    guard temiz.contains("|") else { return nil }
    var govde = temiz
    if govde.hasPrefix("|") { govde.removeFirst() }
    if govde.hasSuffix("|") {
        let kacisSayisi = govde.dropLast().reversed().prefix { $0 == "\\" }.count
        if kacisSayisi.isMultiple(of: 2) { govde.removeLast() }
    }
    var hucreler: [String] = []
    var hucre = ""
    var kacis = false
    for karakter in govde {
        if kacis { hucre.append(karakter); kacis = false }
        else if karakter == "\\" { hucre.append(karakter); kacis = true }
        else if karakter == "|" { hucreler.append(hucre.trimmingCharacters(in: .whitespaces)); hucre = "" }
        else { hucre.append(karakter) }
    }
    hucreler.append(hucre.trimmingCharacters(in: .whitespaces))
    return hucreler.count >= kTabloEnAzSutun ? hucreler : nil
}

package func tabloAyiracSatiriMi(_ satir: String, sutun: Int) -> Bool {
    guard let hucreler = tabloHucreleri(satir), hucreler.count == sutun else { return false }
    return hucreler.allSatisfy { hucre in
        let cizgi = hucre.trimmingCharacters(in: .whitespaces)
        let orta = cizgi.trimmingCharacters(in: CharacterSet(charactersIn: ":"))
        return orta.count >= 3 && orta.allSatisfy { $0 == "-" }
    }
}

package func tabloAnahtariMi(_ satir: String, sonraki: String) -> Int? {
    guard let hucreler = tabloHucreleri(satir),
          tabloAyiracSatiriMi(sonraki, sutun: hucreler.count) else { return nil }
    return hucreler.count
}

/// Sütunlar daraltılırken hiçbir sütunun altına inemeyeceği görünür genişlik.
package let kTabloEnAzSutunGenisligi = 8

/// Görseldeki bir hücre parçasının konumu. Parçaların kaynak aralıkları hücre metninin
/// kesintisiz dilimleridir; böylece sarılan satırlarda da karakter kaybolmaz, görsel
/// konum kaynağa birebir eşlenir. Kesim boşluğu önceki parçanın kaynak aralığında
/// kalır ama görselde çizilmez (dolgu içinde sayılır); bu yüzden `gorselAralik`,
/// kaynak dilimin çizilen ön eki olabilir ama hiçbir görsel satır boşlukla başlamaz.
package struct TabloHucreParcasi {
    /// Görsel metindeki hücre içeriği (dolgu ve çerçeve dışında).
    package let gorselAralik: NSRange
    /// Hücrenin mantıksal (sarılmamış) görünen metnindeki karşılığı.
    package let kaynakAralik: NSRange
}

package struct TabloGorsel {
    package let metin: String
    package let satirTurleri: [TabloSatiriTuru]
    /// [mantıksal satır][sütun] → görsel satır sırasındaki parçalar. Her sütun, mantıksal
    /// satırın tüm görsel satırları için bir parça taşır; kısa hücrelerde boş yer tutucu olur.
    package let hucreParcalari: [[[TabloHucreParcasi]]]
    package let genislikler: [Int]
}

private func tabloKarakterGenisligi(_ karakter: Character) -> Int {
    guard let ilk = karakter.unicodeScalars.first else { return 0 }
    let genis = (0x1100...0x115F).contains(ilk.value) || (0x2E80...0xA4CF).contains(ilk.value) ||
        (0xAC00...0xD7A3).contains(ilk.value) || (0xF900...0xFAFF).contains(ilk.value) ||
        (0xFF00...0xFF60).contains(ilk.value) || (0x1F300...0x1FAFF).contains(ilk.value)
    return genis ? 2 : 1
}

/// Monospace tabloda her hücrenin kapladığı sütun sayısı. Türkçe harfler tek hücredir;
/// CJK ve emoji gibi terminalde çift hücre kaplayan karakterler iki sütun sayılır.
package func tabloGoruntuGenisligi(_ metin: String) -> Int {
    metin.reduce(0) { $0 + tabloKarakterGenisligi($1) }
}

/// Hücre metnini görünür genişliğe göre kesintisiz dilimlere böler. Kısa kelimeler
/// boşluktan, tek başına sığmayan uzun kelimeler karakter sınırından bölünür. Kesim
/// noktasındaki (ve izleyen) boşluklar önceki parçada kalır; böylece hiçbir parça
/// boşlukla başlamaz, parçaların birleşimi kaynağı verir ve görsel sütun kaymaz.
private func tabloMetniniSar(_ metin: String, genislik: Int) -> [NSRange] {
    let toplamUzunluk = (metin as NSString).length
    guard toplamUzunluk > 0, genislik > 0 else { return [NSRange(location: 0, length: toplamUzunluk)] }
    var araliklar: [NSRange] = []
    var bas = metin.startIndex
    while bas < metin.endIndex {
        var i = bas
        var genislikToplam = 0
        var sonBosluk: String.Index?
        var kesim = bas
        while i < metin.endIndex {
            let karakter = metin[i]
            let gen = tabloKarakterGenisligi(karakter)
            if genislikToplam + gen > genislik { break }
            genislikToplam += gen
            i = metin.index(after: i)
            kesim = i
            if karakter == " " { sonBosluk = i }
        }
        if kesim == bas {
            // Tek karakter bile sığmıyor (aşırı dar sütun): sonsuz döngü yerine bir karakter al.
            kesim = metin.index(after: bas)
        } else if kesim < metin.endIndex, metin[kesim] != " ", let bosluk = sonBosluk, bosluk > bas, bosluk < kesim,
                  metin[bas..<bosluk].contains(where: { $0 != " " }) {
            // Yalnızca sonraki karakter boşluk değilken geri sarılır: tam sığan son sözcük
            // alt satıra inmemeli. Kesim, boşluktan hemen sonraya (sözcüğün başına) çekilir;
            // boşluk önceki parçada kalır, görselde çizilmez, sonraki parça sözcükle başlar.
            kesim = bosluk
        }
        if kesim > bas, kesim < metin.endIndex, metin[kesim] == " ",
           metin[bas..<kesim].contains(where: { $0 != " " }) {
            // Kesim tam sözcük sonuna denk gelip boşluk sonraki parçada kalacakken boşlukların
            // tamamı önceki parçanın kaynak aralığına alınır: görselde çizilmez (dolgu sayılır),
            // sütun kaymaz, kaynak eşlemesinde kaybolmaz.
            while kesim < metin.endIndex, metin[kesim] == " " { kesim = metin.index(after: kesim) }
        }
        let basUTF16 = metin.utf16.distance(from: metin.startIndex, to: bas)
        let sonUTF16 = metin.utf16.distance(from: metin.startIndex, to: kesim)
        araliklar.append(NSRange(location: basUTF16, length: sonUTF16 - basUTF16))
        bas = kesim
    }
    return araliklar
}

/// Sütun genişliklerini toplam sınıra sığdırır: en geniş sütunlar önce kısılır, kimse
/// en az genişliğin altına inmez. En az genişlikler bile sığmıyorsa doğal genişlikler
/// korunur (yatay kaydırma); böylece tablo okunamaz hale gelmez.
private func tabloGenislikleriniSinirla(_ dogal: [Int], enCokKarakterSutunu: Int?) -> [Int] {
    guard let sinir = enCokKarakterSutunu, !dogal.isEmpty, sinir > 0 else { return dogal }
    let cerceve = 3 * dogal.count + 1
    let butce = sinir - cerceve
    guard butce > 0, dogal.reduce(0, +) > butce else { return dogal }
    // Önce herkes en az genişlikte (kTabloEnAzSutunGenisligi) tutulmaya çalışılır; bütçe
    // yetmezse özgün en küçük genişliğe (4) inilir, o da yetmezse doğal genişlik kalır.
    for tabanSiniri in [kTabloEnAzSutunGenisligi, 4] {
        let tabanlar = dogal.map { min($0, tabanSiniri) }
        guard tabanlar.reduce(0, +) <= butce else { continue }
        var alt = 0, ust = dogal.max() ?? 0
        while alt < ust {
            let orta = (alt + ust + 1) / 2
            let toplam = zip(dogal, tabanlar).reduce(0) { $0 + min($1.0, max($1.1, orta)) }
            if toplam <= butce { alt = orta } else { ust = orta - 1 }
        }
        return zip(dogal, tabanlar).map { min($0, max($1, alt)) }
    }
    return dogal
}

/// Markdown hücrelerini gerçek bir ızgara hissi veren, düzenlenebilir Unicode kutu çizgilerine dönüştürür.
/// `enCokKarakterSutunu` nil iken çıktı özgün tek satırlı görünümle birebir aynıdır.
package func tabloGorunumunuUret(baslik: [String], govde: [[String]], enCokKarakterSutunu: Int? = nil) -> TabloGorsel {
    let tumSatirlar = [baslik] + govde
    let sutunSayisi = baslik.count
    let temizHucreler: [[String]] = tumSatirlar.map { satir in
        (0..<sutunSayisi).map { sutun in
            (satir.indices.contains(sutun) ? satir[sutun] : "").trimmingCharacters(in: .whitespaces)
        }
    }
    let dogalGenislikler = (0..<sutunSayisi).map { sutun in
        max(4, temizHucreler.map { tabloGoruntuGenisligi($0[sutun]) }.max() ?? 0)
    }
    let genislikler = tabloGenislikleriniSinirla(dogalGenislikler, enCokKarakterSutunu: enCokKarakterSutunu)
    let sarilmis: [[[NSRange]]] = temizHucreler.map { satir in
        genislikler.indices.map { sutun in tabloMetniniSar(satir[sutun], genislik: genislikler[sutun]) }
    }
    var metin = ""
    var metinUzunlugu = 0
    var turler: [TabloSatiriTuru] = []
    var hucreParcalari: [[[TabloHucreParcasi]]] = []
    func cizgiEkle(_ sol: Character, _ ara: Character, _ sag: Character) {
        var satir = String(sol)
        for (i, genislik) in genislikler.enumerated() {
            if i > 0 { satir.append(ara) }
            satir += String(repeating: "─", count: genislik + 2)
        }
        satir.append(sag); satir.append("\n")
        metin += satir
        metinUzunlugu += (satir as NSString).length
        turler.append(.cerceve)
    }
    func hucreSatirlariEkle(_ mantiksalSatir: Int, _ tur: TabloSatiriTuru) {
        let sutunParcalari = sarilmis[mantiksalSatir]
        let satirSayisi = max(1, sutunParcalari.map(\.count).max() ?? 1)
        var mantiksalParcalar: [[TabloHucreParcasi]] = genislikler.indices.map { _ in [] }
        for satirNo in 0..<satirSayisi {
            var satirMetni = "│"
            var satirUzunlugu = 1
            var buSatir: [TabloHucreParcasi] = []
            for sutun in genislikler.indices {
                let hucreNS = temizHucreler[mantiksalSatir][sutun] as NSString
                let parcalar = sutunParcalari[sutun]
                let aralik = satirNo < parcalar.count ? parcalar[satirNo]
                    : NSRange(location: hucreNS.length, length: 0)
                // Kesim boşluğu kaynak aralıkta kalır ama çizilmez: sondaki boşluklar dolgu
                // sayılır, böylece görsel satır boşlukla başlamaz ve sütun hizası kaymaz.
                let kaynakIcerik = hucreNS.substring(with: aralik)
                let icerik = String(kaynakIcerik.prefix(kaynakIcerik.count
                    - kaynakIcerik.reversed().prefix(while: { $0 == " " }).count))
                let bosluk = max(0, genislikler[sutun] - tabloGoruntuGenisligi(icerik))
                let icerikBas = metinUzunlugu + satirUzunlugu + 1
                let parcaMetni = " " + icerik + String(repeating: " ", count: bosluk) + " "
                satirMetni += parcaMetni + "│"
                satirUzunlugu += (parcaMetni as NSString).length + 1
                buSatir.append(TabloHucreParcasi(
                    gorselAralik: NSRange(location: icerikBas, length: (icerik as NSString).length),
                    kaynakAralik: aralik))
            }
            if genislikler.isEmpty { satirMetni += "│"; satirUzunlugu += 1 }
            satirMetni += "\n"
            satirUzunlugu += 1
            metin += satirMetni
            metinUzunlugu += satirUzunlugu
            turler.append(tur)
            for sutun in buSatir.indices { mantiksalParcalar[sutun].append(buSatir[sutun]) }
        }
        hucreParcalari.append(mantiksalParcalar)
    }
    cizgiEkle("┌", "┬", "┐")
    if !tumSatirlar.isEmpty {
        hucreSatirlariEkle(0, .baslik)
        cizgiEkle("├", "┼", "┤")
        for satir in 1..<tumSatirlar.count {
            hucreSatirlariEkle(satir, (satir - 1).isMultiple(of: 2) ? .govde : .govdeAlternatif)
        }
    }
    cizgiEkle("└", "┴", "┘")
    return TabloGorsel(metin: metin, satirTurleri: turler, hucreParcalari: hucreParcalari, genislikler: genislikler)
}

/// Kutulu editör görünümünü standart Markdown tablosuna çevirir. Çerçeve zarar görürse
/// boş dönüş yapılır; böylece kullanıcının metni sessizce kaybolmaz. Yalnızca `kTabloModeli`
/// özniteliği olmayan eski yol bunu çağırır: sarılan görseli tahminle birleştirmek veriyi
/// bozabilir, bu yüzden modelli tablolar her zaman kaynak Markdown'ından kaydolur.
package func tabloGorselindenMarkdownUret(_ metin: String) -> String? {
    let hamSatirlar = metin.split(separator: "\n", omittingEmptySubsequences: false)
    let gorunenSatirlar = hamSatirlar.last?.isEmpty == true ? hamSatirlar.dropLast() : hamSatirlar[...]
    guard gorunenSatirlar.count >= 5 else { return nil }

    func cerceveMi(_ satir: Substring, sol: Character, ara: Character, sag: Character) -> Bool {
        guard satir.first == sol, satir.last == sag else { return false }
        return satir.dropFirst().dropLast().allSatisfy { $0 == "─" || $0 == ara }
    }
    guard cerceveMi(gorunenSatirlar.first!, sol: "┌", ara: "┬", sag: "┐"),
          cerceveMi(gorunenSatirlar[gorunenSatirlar.startIndex + 2], sol: "├", ara: "┼", sag: "┤"),
          cerceveMi(gorunenSatirlar.last!, sol: "└", ara: "┴", sag: "┘") else { return nil }

    var satirlar: [[String]] = []
    for (sira, satir) in gorunenSatirlar.enumerated() {
        if sira == 0 || sira == 2 || sira == gorunenSatirlar.count - 1 { continue }
        guard satir.first == "│", satir.last == "│" else { return nil }
        let ic = satir.dropFirst().dropLast().split(separator: "│", omittingEmptySubsequences: false)
        let hucreler = ic.map { String($0).trimmingCharacters(in: .whitespaces) }
        guard hucreler.count >= kTabloEnAzSutun else { return nil }
        satirlar.append(hucreler)
    }
    guard let baslik = satirlar.first, satirlar.dropFirst().allSatisfy({ $0.count == baslik.count }) else { return nil }
    func satirMetni(_ hucreler: [String]) -> String { "| " + hucreler.joined(separator: " | ") + " |\n" }
    var sonuc = satirMetni(baslik)
    sonuc += satirMetni(Array(repeating: "---", count: baslik.count))
    for satir in satirlar.dropFirst() { sonuc += satirMetni(satir) }
    return sonuc
}

/// Görseli modelinden ayrılmış tabloyu eski modelin parça geometrisiyle kurtarır.
/// Çerçeve sağlam ve satır sayısı aynıysa her hücrenin yeni metni görselden okunur:
/// dokunulmayan parçalar kaynak dilimini aynen korur, dokunulan parça görseli alır ve
/// kesim boşluğu eski dilimden geri konur. Çerçeve bozuksa ya da hücrede gerçek `│`
/// varsa `nil` döner; çağıran ham metni korumak ya da kaydı durdurmak zorundadır.
package func tabloModeliniGorseldenKurtar(_ model: TabloModeli, gorselMetni: String) -> TabloModeli? {
    var satirlar = gorselMetni.components(separatedBy: "\n")
    if satirlar.last?.isEmpty == true { satirlar.removeLast() }
    let eskiGorsel = model.gorsel()
    guard satirlar.count == eskiGorsel.satirTurleri.count, model.satirSayisi >= 2, model.sutunSayisi >= 2 else { return nil }
    func cerceveMi(_ satir: String, sol: Character, ara: Character, sag: Character) -> Bool {
        guard satir.first == sol, satir.last == sag else { return false }
        return satir.dropFirst().dropLast().allSatisfy { $0 == "─" || $0 == ara }
    }
    guard cerceveMi(satirlar.first!, sol: "┌", ara: "┬", sag: "┐"),
          cerceveMi(satirlar.last!, sol: "└", ara: "┴", sag: "┘") else { return nil }
    var parcaMetinleri: [[[String]]] = []
    var indis = 1
    for r in 0..<model.satirSayisi {
        var sutunParcalari: [[String]] = Array(repeating: [], count: model.sutunSayisi)
        let satirSayisi = max(1, (0..<model.sutunSayisi).map { model.hucreParcalari(satir: r, sutun: $0)?.count ?? 0 }.max() ?? 1)
        for _ in 0..<satirSayisi {
            guard indis < satirlar.count else { return nil }
            let satir = satirlar[indis]; indis += 1
            guard satir.hasPrefix("│"), satir.hasSuffix("│") else { return nil }
            let segs = satir.dropFirst().dropLast()
                .split(separator: "│", omittingEmptySubsequences: false)
                .map { String($0).trimmingCharacters(in: .whitespaces) }
            guard segs.count == model.sutunSayisi else { return nil }
            for sutun in segs.indices { sutunParcalari[sutun].append(segs[sutun]) }
        }
        if r == 0 {
            guard indis < satirlar.count, cerceveMi(satirlar[indis], sol: "├", ara: "┼", sag: "┤") else { return nil }
            indis += 1
        }
        parcaMetinleri.append(sutunParcalari)
    }
    guard indis == satirlar.count - 1 else { return nil }
    var sonuc = model
    for r in 0..<model.satirSayisi {
        for sutun in 0..<model.sutunSayisi {
            guard let eskiGorunen = model.gorunenMetin(satir: r, sutun: sutun),
                  let parcalar = model.hucreParcalari(satir: r, sutun: sutun) else { return nil }
            let ns = eskiGorunen as NSString
            var yeniGorunen = ""
            for (i, parca) in parcalar.enumerated() {
                let dilim = parca.kaynakAralik.location <= ns.length
                    && NSMaxRange(parca.kaynakAralik) <= ns.length
                    ? ns.substring(with: parca.kaynakAralik) : ""
                let eskiVisual = String(dilim.reversed().drop(while: { $0 == " " }).reversed())
                guard i < parcaMetinleri[r][sutun].count else { return nil }
                let yeniVisual = parcaMetinleri[r][sutun][i]
                if yeniVisual == eskiVisual {
                    yeniGorunen += dilim
                } else {
                    // Kesim boşluğu görselde çizilmez; eski dilimin sondaki boşluğu kaynakta kalır.
                    yeniGorunen += yeniVisual + String(dilim.reversed().prefix(while: { $0 == " " }).reversed())
                }
            }
            if yeniGorunen != eskiGorunen, !sonuc.hucreyiGuncelle(satir: r, sutun: sutun, metin: yeniGorunen) { return nil }
        }
    }
    return sonuc
}

/// İlk başlığı seçer; kullanıcı yazmaya başlayınca tablo doğrudan adlandırılabilir.
package func tabloIlkHucreAraligi(sutun: Int) -> NSRange {
    let gorsel = tabloGorunumunuUret(baslik: (1...sutun).map { "Başlık \($0)" },
                                     govde: [Array(repeating: "Hücre", count: sutun)]).metin as NSString
    return gorsel.range(of: "Başlık 1")
}
