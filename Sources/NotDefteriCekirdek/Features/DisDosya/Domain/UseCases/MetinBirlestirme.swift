import Foundation

private let kFarkEsigi = 4000

private enum SatirSonu: Equatable {
    case yok, lf, crlf, cr

    var baytlar: [UInt8] {
        switch self {
        case .yok: return []
        case .lf: return [10]
        case .crlf: return [13, 10]
        case .cr: return [13]
        }
    }
}

private struct HamSatir {
    let icerik: [UInt8]
    let son: SatirSonu
}

private struct FarkBlogu: Equatable {
    let eskiBas: Int
    let eskiSon: Int
    let yeniBas: Int
    let yeniSon: Int
}

private func satirParcalari(_ metin: String) -> [HamSatir] {
    let baytlar = Array(metin.utf8)
    var sonuc: [HamSatir] = []
    var bas = 0
    var i = 0
    while i < baytlar.count {
        if baytlar[i] == 13 {
            var son = SatirSonu.cr
            let bitis = i
            if i + 1 < baytlar.count, baytlar[i + 1] == 10 {
                son = .crlf
                i += 2
            } else {
                i += 1
            }
            sonuc.append(HamSatir(icerik: Array(baytlar[bas..<bitis]), son: son))
            bas = i
        } else if baytlar[i] == 10 {
            sonuc.append(HamSatir(icerik: Array(baytlar[bas..<i]), son: .lf))
            i += 1
            bas = i
        } else {
            i += 1
        }
    }
    if bas < baytlar.count {
        sonuc.append(HamSatir(icerik: Array(baytlar[bas...]), son: .yok))
    }
    return sonuc
}

private func crlfLfyeCevir(_ metin: String) -> String {
    let baytlar = Array(metin.utf8)
    if !baytlar.contains(13) { return metin }
    var sonuc: [UInt8] = []
    sonuc.reserveCapacity(baytlar.count)
    var i = 0
    while i < baytlar.count {
        if baytlar[i] == 13 {
            if i + 1 < baytlar.count, baytlar[i + 1] == 10 { i += 1 }
            sonuc.append(10)
        } else {
            sonuc.append(baytlar[i])
        }
        i += 1
    }
    return String(decoding: sonuc, as: UTF8.self)
}

private func lfSatirlari(_ metin: String) -> [[UInt8]] {
    let baytlar = Array(metin.utf8)
    var sonuc: [[UInt8]] = []
    var bas = 0
    var i = 0
    while i < baytlar.count {
        if baytlar[i] == 10 {
            sonuc.append(Array(baytlar[bas...i]))
            bas = i + 1
        }
        i += 1
    }
    if bas < baytlar.count {
        sonuc.append(Array(baytlar[bas...]))
    }
    return sonuc
}

private func kucukEslesmeler(_ eski: [Int], _ yeni: [Int],
                             eskiOfset: Int, yeniOfset: Int) -> [(eski: Int, yeni: Int)] {
    let en = eski.count, yn = yeni.count
    let fark = yeni.difference(from: eski)
    var cikan = [Bool](repeating: false, count: en)
    var eklenen = [Bool](repeating: false, count: yn)
    for degisim in fark {
        switch degisim {
        case .remove(let sira, _, _):
            if sira < en { cikan[sira] = true }
        case .insert(let sira, _, _):
            if sira < yn { eklenen[sira] = true }
        }
    }
    var sonuc: [(eski: Int, yeni: Int)] = []
    var i = 0, j = 0
    while i < en, j < yn {
        if cikan[i] { i += 1; continue }
        if eklenen[j] { j += 1; continue }
        sonuc.append((eskiOfset + i, yeniOfset + j))
        i += 1; j += 1
    }
    return sonuc
}

/// İki tarafta da bir kez geçen öğelerden en uzun artan alt diziyi seçer.
private func capalariBul(_ eski: [Int], _ e0: Int, _ e1: Int,
                         _ yeni: [Int], _ y0: Int, _ y1: Int) -> [(eski: Int, yeni: Int)] {
    var eskiTekil: [Int: Int] = [:]
    eskiTekil.reserveCapacity(e1 - e0)
    for i in e0..<e1 {
        let k = eski[i]
        eskiTekil[k] = eskiTekil[k] == nil ? i : -1
    }
    var yeniTekil: [Int: Int] = [:]
    yeniTekil.reserveCapacity(y1 - y0)
    for j in y0..<y1 {
        let k = yeni[j]
        yeniTekil[k] = yeniTekil[k] == nil ? j : -1
    }
    var capaE: [Int] = []
    var capaY: [Int] = []
    for i in e0..<e1 {
        let k = eski[i]
        guard eskiTekil[k] == i, let y = yeniTekil[k], y >= 0 else { continue }
        capaE.append(i)
        capaY.append(y)
    }
    if capaY.isEmpty { return [] }
    var kuyrukDeger: [Int] = []
    var kuyrukSira: [Int] = []
    kuyrukDeger.reserveCapacity(capaY.count)
    kuyrukSira.reserveCapacity(capaY.count)
    var onceki = [Int](repeating: -1, count: capaY.count)
    for idx in 0..<capaY.count {
        let v = capaY[idx]
        var lo = 0, hi = kuyrukDeger.count
        while lo < hi {
            let orta = (lo + hi) / 2
            if kuyrukDeger[orta] < v { lo = orta + 1 } else { hi = orta }
        }
        if lo > 0 { onceki[idx] = kuyrukSira[lo - 1] }
        if lo == kuyrukDeger.count {
            kuyrukDeger.append(v)
            kuyrukSira.append(idx)
        } else {
            kuyrukDeger[lo] = v
            kuyrukSira[lo] = idx
        }
    }
    var secili: [Int] = []
    var cur = kuyrukSira[kuyrukSira.count - 1]
    while cur >= 0 {
        secili.append(cur)
        cur = onceki[cur]
    }
    secili.reverse()
    return secili.map { (capaE[$0], capaY[$0]) }
}

private enum EslesmeIsi {
    case bolge(Int, Int, Int, Int)
    case aralik(Int, Int, Int)
}

private func tamsayiEslesmeler(_ eski: [Int], _ yeni: [Int]) -> [(eski: Int, yeni: Int)] {
    let n = eski.count, m = yeni.count
    if n == 0 || m == 0 { return [] }
    var sonuc: [(eski: Int, yeni: Int)] = []
    sonuc.reserveCapacity(min(n, m))
    var yigin: [EslesmeIsi] = [.bolge(0, n, 0, m)]
    while let isi = yigin.popLast() {
        switch isi {
        case .aralik(let eBas, let eSon, let yBas):
            for k in 0..<(eSon - eBas) { sonuc.append((eBas + k, yBas + k)) }
        case .bolge(var e0, var e1, var y0, var y1):
            while e0 < e1, y0 < y1, eski[e0] == yeni[y0] {
                sonuc.append((e0, y0))
                e0 += 1; y0 += 1
            }
            var s = 0
            while e0 < e1 - s, y0 < y1 - s, eski[e1 - 1 - s] == yeni[y1 - 1 - s] { s += 1 }
            if s > 0 {
                let eSon = e1, ySonBas = y1 - s
                e1 -= s; y1 -= s
                yigin.append(.aralik(eSon - s, eSon, ySonBas))
            }
            let en = e1 - e0, yn = y1 - y0
            if en == 0 || yn == 0 { continue }
            if en + yn <= kFarkEsigi {
                let a = Array(eski[e0..<e1])
                let b = Array(yeni[y0..<y1])
                sonuc.append(contentsOf: kucukEslesmeler(a, b, eskiOfset: e0, yeniOfset: y0))
                continue
            }
            let capalar = capalariBul(eski, e0, e1, yeni, y0, y1)
            if capalar.isEmpty { continue }
            let son = capalar[capalar.count - 1]
            yigin.append(.bolge(son.eski + 1, e1, son.yeni + 1, y1))
            for idx in stride(from: capalar.count - 1, through: 0, by: -1) {
                let c = capalar[idx]
                yigin.append(.aralik(c.eski, c.eski + 1, c.yeni))
                if idx > 0 {
                    let oncekiCapa = capalar[idx - 1]
                    yigin.append(.bolge(oncekiCapa.eski + 1, c.eski,
                                        oncekiCapa.yeni + 1, c.yeni))
                }
            }
            let ilk = capalar[0]
            yigin.append(.bolge(e0, ilk.eski, y0, ilk.yeni))
        }
    }
    return sonuc
}

package func eslesmeler<T: Hashable>(_ eski: [T], _ yeni: [T]) -> [(eski: Int, yeni: Int)] {
    if eski.isEmpty || yeni.isEmpty { return [] }
    var kimlikler: [T: Int] = [:]
    kimlikler.reserveCapacity(eski.count + yeni.count)
    var eskiId = [Int](repeating: 0, count: eski.count)
    var yeniId = [Int](repeating: 0, count: yeni.count)
    var sonraki = 0
    for i in 0..<eski.count {
        let oge = eski[i]
        if let id = kimlikler[oge] {
            eskiId[i] = id
        } else {
            kimlikler[oge] = sonraki
            eskiId[i] = sonraki
            sonraki += 1
        }
    }
    for j in 0..<yeni.count {
        let oge = yeni[j]
        if let id = kimlikler[oge] {
            yeniId[j] = id
        } else {
            kimlikler[oge] = sonraki
            yeniId[j] = sonraki
            sonraki += 1
        }
    }
    return tamsayiEslesmeler(eskiId, yeniId)
}

private func eslesmeleriBul<T: Hashable>(_ eski: [T], _ yeni: [T]) -> [(eski: Int, yeni: Int)] {
    eslesmeler(eski, yeni)
}

private func farkBloklari<T: Hashable>(_ eski: [T], _ yeni: [T]) -> [FarkBlogu] {
    if eski.isEmpty, yeni.isEmpty { return [] }
    let eslesen = eslesmeler(eski, yeni)
    if eslesen.isEmpty {
        return [FarkBlogu(eskiBas: 0, eskiSon: eski.count, yeniBas: 0, yeniSon: yeni.count)]
    }
    var bloklar: [FarkBlogu] = []
    var oncekiE = 0, oncekiY = 0
    for m in eslesen {
        if m.eski > oncekiE || m.yeni > oncekiY {
            bloklar.append(FarkBlogu(eskiBas: oncekiE, eskiSon: m.eski,
                                     yeniBas: oncekiY, yeniSon: m.yeni))
        }
        oncekiE = m.eski + 1; oncekiY = m.yeni + 1
    }
    if oncekiE < eski.count || oncekiY < yeni.count {
        bloklar.append(FarkBlogu(eskiBas: oncekiE, eskiSon: eski.count,
                                 yeniBas: oncekiY, yeniSon: yeni.count))
    }
    return bloklar
}

private func cogunlukSonu(_ satirlar: [HamSatir]) -> SatirSonu? {
    var lf = 0, crlf = 0, cr = 0
    for satir in satirlar {
        switch satir.son {
        case .lf: lf += 1
        case .crlf: crlf += 1
        case .cr: cr += 1
        case .yok: break
        }
    }
    if lf == 0, crlf == 0, cr == 0 { return nil }
    if lf >= crlf, lf >= cr { return .lf }
    return crlf >= cr ? .crlf : .cr
}

package func satirSonlariniKoru(asil: String, yeni: String, acilis: String? = nil) -> String {
    let acilisMetni = acilis ?? asil
    let yeniLF = crlfLfyeCevir(yeni)
    // Geri alma açılış dosyasına bayt bayt dönmeli; bu yol diğer kurallardan önce gelir.
    if yeniLF.utf8.elementsEqual(crlfLfyeCevir(acilisMetni).utf8) { return acilisMetni }
    if yeniLF.utf8.elementsEqual(crlfLfyeCevir(asil).utf8) { return asil }

    let asilSatirlar = satirParcalari(asil)
    let acilisSatirlar = satirParcalari(acilisMetni)
    let yeniSatirlar = satirParcalari(yeniLF)
    let eskiIcerik = asilSatirlar.map(\.icerik)
    let yeniIcerik = yeniSatirlar.map(\.icerik)
    let bloklar = farkBloklari(eskiIcerik, yeniIcerik)

    let cogunluk: SatirSonu
    if let asilCogunluk = cogunlukSonu(asilSatirlar) {
        cogunluk = asilCogunluk
    } else if let acilisCogunluk = cogunlukSonu(acilisSatirlar) {
        cogunluk = acilisCogunluk
    } else {
        cogunluk = .lf
    }

    // Açılış eşlemesi yalnızca fark varsa ve açılış asıl metinden farklıysa pahalıdır.
    var acilisSonlari: [Int: SatirSonu] = [:]
    if !bloklar.isEmpty, !acilisMetni.utf8.elementsEqual(asil.utf8), !yeniSatirlar.isEmpty {
        let acilisIcerik = acilisSatirlar.map(\.icerik)
        let eslesen = eslesmeleriBul(acilisIcerik, yeniIcerik)
        acilisSonlari.reserveCapacity(eslesen.count)
        for eslesme in eslesen {
            acilisSonlari[eslesme.yeni] = acilisSatirlar[eslesme.eski].son
        }
    }

    var cikti: [UInt8] = []
    var o = 0, n = 0
    func yaz(_ icerik: [UInt8], _ son: SatirSonu) {
        cikti.append(contentsOf: icerik)
        cikti.append(contentsOf: son.baytlar)
    }
    func esleseniYaz(_ eski: HamSatir, _ yeni: HamSatir) {
        // Yeni satır sonlandırılmamışsa sonsuz kalır; eski sonsuzsa çoğunluk sonu kullanılır.
        let son: SatirSonu
        if yeni.son == .yok { son = .yok }
        else if eski.son == .yok { son = cogunluk }
        else { son = eski.son }
        yaz(eski.icerik, son)
    }
    func acilisSoni(_ yi: Int) -> SatirSonu? {
        guard let son = acilisSonlari[yi] else { return nil }
        return son == .yok ? cogunluk : son
    }

    for blok in bloklar {
        while o < blok.eskiBas {
            if n < yeniSatirlar.count { esleseniYaz(asilSatirlar[o], yeniSatirlar[n]); n += 1 }
            else { yaz(asilSatirlar[o].icerik, asilSatirlar[o].son) }
            o += 1
        }
        let eskiSay = blok.eskiSon - blok.eskiBas
        let yeniSay = blok.yeniSon - blok.yeniBas
        for i in 0..<yeniSay {
            let yi = blok.yeniBas + i
            let ys = yeniSatirlar[yi]
            let son: SatirSonu
            if ys.son == .yok {
                son = .yok
            } else if i < eskiSay {
                let es = asilSatirlar[blok.eskiBas + i]
                son = acilisSoni(yi) ?? (es.son == .yok ? cogunluk : es.son)
            } else {
                son = acilisSoni(yi) ?? cogunluk
            }
            yaz(ys.icerik, son)
        }
        o = blok.eskiSon
        n = blok.yeniSon
    }
    while o < asilSatirlar.count {
        if n < yeniSatirlar.count { esleseniYaz(asilSatirlar[o], yeniSatirlar[n]); n += 1 }
        else { yaz(asilSatirlar[o].icerik, asilSatirlar[o].son) }
        o += 1
    }
    return String(decoding: cikti, as: UTF8.self)
}

package enum BirlestirmeInceligi {
    case karakter, satir
}

private func satirlariBirlestir(_ satirlar: [[UInt8]]) -> [UInt8] {
    var sonuc: [UInt8] = []
    for satir in satirlar { sonuc.append(contentsOf: satir) }
    return sonuc
}

private func skalerDizisi(_ metin: String) -> [Unicode.Scalar] {
    Array(metin.unicodeScalars)
}

private func karakterBirlestir(taban: String, asil: String, yeni: String) -> String {
    let tb = Array(taban.utf8), ab = Array(asil.utf8), yb = Array(yeni.utf8)
    if ab == yb { return asil }
    if ab == tb { return yeni }
    if yb == tb { return asil }

    let ts = skalerDizisi(taban), asl = skalerDizisi(asil), ys = skalerDizisi(yeni)
    var p = 0
    while p < ts.count, p < ys.count, ts[p].value == ys[p].value { p += 1 }
    var s = 0
    while s < ts.count - p, s < ys.count - p,
          ts[ts.count - 1 - s].value == ys[ys.count - 1 - s].value { s += 1 }
    let eskiBas = p, eskiSon = ts.count - s
    let yeniOrta = Array(ys[p..<(ys.count - s)])

    let eslesmeler = eslesmeleriBul(ts, asl)
    var tabanEsleme = [Int?](repeating: nil, count: ts.count)
    for eslesme in eslesmeler { tabanEsleme[eslesme.eski] = eslesme.yeni }

    func sinirEsle(_ b: Int) -> Int? {
        let n = ts.count
        if n == 0 { return asl.isEmpty ? 0 : nil }
        if b == 0 {
            guard let a = tabanEsleme[0] else { return nil }
            return a == 0 ? 0 : nil
        }
        if b == n {
            guard let a = tabanEsleme[n - 1] else { return nil }
            return a + 1 == asl.count ? a + 1 : nil
        }
        switch (tabanEsleme[b - 1], tabanEsleme[b]) {
        case let (x?, y?):
            return x + 1 == y ? x + 1 : nil
        case let (nil, y?):
            return y
        case let (x?, nil):
            return x + 1
        case (nil, nil):
            return nil
        }
    }

    let asilBas: Int, asilSon: Int
    if eskiBas == eskiSon {
        guard let ap = sinirEsle(eskiBas) else { return yeni }
        asilBas = ap
        asilSon = ap
    } else {
        guard let ap = sinirEsle(eskiBas), let aq = sinirEsle(eskiSon), ap <= aq else { return yeni }
        var eslenen = 0
        for i in eskiBas..<eskiSon {
            guard let ai = tabanEsleme[i], ai >= ap, ai < aq else { return yeni }
            eslenen += 1
        }
        if eslenen != aq - ap { return yeni }
        asilBas = ap
        asilSon = aq
    }

    var sonuc = String.UnicodeScalarView()
    for i in 0..<asilBas { sonuc.append(asl[i]) }
    for skaler in yeniOrta { sonuc.append(skaler) }
    if asilSon < asl.count {
        for i in asilSon..<asl.count { sonuc.append(asl[i]) }
    }
    return String(sonuc)
}

private func catismaCoz(taban: [[UInt8]], asil: [[UInt8]], yeni: [[UInt8]],
                        incelik: BirlestirmeInceligi) -> [UInt8] {
    switch incelik {
    case .satir:
        return satirlariBirlestir(yeni)
    case .karakter:
        if taban.count == asil.count, asil.count == yeni.count {
            var sonuc: [UInt8] = []
            for i in 0..<taban.count {
                let tb = String(decoding: taban[i], as: UTF8.self)
                let ab = String(decoding: asil[i], as: UTF8.self)
                let yb = String(decoding: yeni[i], as: UTF8.self)
                sonuc.append(contentsOf: karakterBirlestir(taban: tb, asil: ab, yeni: yb).utf8)
            }
            return sonuc
        }
        let tb = String(decoding: satirlariBirlestir(taban), as: UTF8.self)
        let ab = String(decoding: satirlariBirlestir(asil), as: UTF8.self)
        let yb = String(decoding: satirlariBirlestir(yeni), as: UTF8.self)
        return Array(karakterBirlestir(taban: tb, asil: ab, yeni: yb).utf8)
    }
}

package func ucYonluBirlestir(asil: String, taban: String, yeni: String,
                             incelik: BirlestirmeInceligi) -> String {
    let aB = Array(asil.utf8), tB = Array(taban.utf8), yB = Array(yeni.utf8)
    if aB == tB { return yeni }
    if yB == tB { return asil }

    let tabanSatir = lfSatirlari(taban)
    let asilSatir = lfSatirlari(asil)
    let yeniSatir = lfSatirlari(yeni)
    let asilFark = farkBloklari(tabanSatir, asilSatir)
    let yeniFark = farkBloklari(tabanSatir, yeniSatir)

    var cikti: [UInt8] = []
    var b = 0, a = 0, y = 0
    var ia = 0, iy = 0

    func ekleSatir(_ satirlar: [[UInt8]], _ bas: Int, _ son: Int) {
        if bas < son {
            for i in bas..<son { cikti.append(contentsOf: satirlar[i]) }
        }
    }
    func bolge(_ satirlar: [[UInt8]], _ basIndex: Int, _ bloklar: [FarkBlogu],
               _ cs: Int, _ ce: Int) -> ([[UInt8]], Int) {
        var sonuc: [[UInt8]] = []
        var taraf = basIndex
        var taban = cs
        for blok in bloklar {
            let bosluk = blok.eskiBas - taban
            if bosluk > 0 {
                sonuc.append(contentsOf: satirlar[taraf..<(taraf + bosluk)])
                taraf += bosluk
                taban = blok.eskiBas
            }
            sonuc.append(contentsOf: satirlar[blok.yeniBas..<blok.yeniSon])
            taraf = blok.yeniSon
            taban = blok.eskiSon
        }
        let kalan = ce - taban
        if kalan > 0 {
            sonuc.append(contentsOf: satirlar[taraf..<(taraf + kalan)])
            taraf += kalan
        }
        return (sonuc, taraf)
    }

    while b < tabanSatir.count || ia < asilFark.count || iy < yeniFark.count {
        let na = ia < asilFark.count ? asilFark[ia] : nil
        let ny = iy < yeniFark.count ? yeniFark[iy] : nil
        let sonrakiBas = min(na?.eskiBas ?? Int.max, ny?.eskiBas ?? Int.max)
        if sonrakiBas == Int.max {
            if a < asilSatir.count {
                for i in a..<asilSatir.count { cikti.append(contentsOf: asilSatir[i]) }
            }
            break
        }
        if b < sonrakiBas {
            let adet = sonrakiBas - b
            ekleSatir(asilSatir, a, a + adet)
            a += adet; y += adet; b = sonrakiBas
            continue
        }

        let aEkle = ia < asilFark.count && asilFark[ia].eskiBas == b && asilFark[ia].eskiSon == b
        let yEkle = iy < yeniFark.count && yeniFark[iy].eskiBas == b && yeniFark[iy].eskiSon == b
        if aEkle && yEkle {
            let ha = asilFark[ia], hy = yeniFark[iy]
            let bolgeA = Array(asilSatir[ha.yeniBas..<ha.yeniSon])
            let bolgeY = Array(yeniSatir[hy.yeniBas..<hy.yeniSon])
            cikti.append(contentsOf: catismaCoz(taban: [], asil: bolgeA, yeni: bolgeY, incelik: incelik))
            a = ha.yeniSon; y = hy.yeniSon; ia += 1; iy += 1
            continue
        }
        if aEkle {
            let h = asilFark[ia]
            ekleSatir(asilSatir, h.yeniBas, h.yeniSon)
            a = h.yeniSon; ia += 1
            continue
        }
        if yEkle {
            let h = yeniFark[iy]
            ekleSatir(yeniSatir, h.yeniBas, h.yeniSon)
            y = h.yeniSon; iy += 1
            continue
        }

        let aBas = ia < asilFark.count && asilFark[ia].eskiBas == b && asilFark[ia].eskiSon > b
        let yBas = iy < yeniFark.count && yeniFark[iy].eskiBas == b && yeniFark[iy].eskiSon > b
        if !aBas && !yBas { break }

        let cs = b
        var ce = b
        var ja = ia, jy = iy
        var blokA: [FarkBlogu] = []
        var blokY: [FarkBlogu] = []
        if ja < asilFark.count, asilFark[ja].eskiBas == b, asilFark[ja].eskiSon > b {
            blokA.append(asilFark[ja]); ce = max(ce, asilFark[ja].eskiSon); ja += 1
        }
        if jy < yeniFark.count, yeniFark[jy].eskiBas == b, yeniFark[jy].eskiSon > b {
            blokY.append(yeniFark[jy]); ce = max(ce, yeniFark[jy].eskiSon); jy += 1
        }

        var degisti = true
        while degisti {
            degisti = false
            while ja < asilFark.count {
                let h = asilFark[ja]
                let iceride = h.eskiBas == h.eskiSon
                    ? (h.eskiBas > cs && h.eskiBas < ce)
                    : (h.eskiBas < ce)
                if !iceride { break }
                blokA.append(h)
                if h.eskiSon > ce { ce = h.eskiSon; degisti = true }
                ja += 1
            }
            while jy < yeniFark.count {
                let h = yeniFark[jy]
                let iceride = h.eskiBas == h.eskiSon
                    ? (h.eskiBas > cs && h.eskiBas < ce)
                    : (h.eskiBas < ce)
                if !iceride { break }
                blokY.append(h)
                if h.eskiSon > ce { ce = h.eskiSon; degisti = true }
                jy += 1
            }
        }

        let (bolgeA, yeniA) = bolge(asilSatir, a, blokA, cs, ce)
        let (bolgeY, yeniY) = bolge(yeniSatir, y, blokY, cs, ce)
        if blokA.isEmpty {
            cikti.append(contentsOf: satirlariBirlestir(bolgeY))
        } else if blokY.isEmpty {
            cikti.append(contentsOf: satirlariBirlestir(bolgeA))
        } else {
            let tabanBolge = Array(tabanSatir[cs..<ce])
            cikti.append(contentsOf: catismaCoz(taban: tabanBolge, asil: bolgeA,
                                                yeni: bolgeY, incelik: incelik))
        }
        a = yeniA; y = yeniY; b = ce; ia = ja; iy = jy
    }
    return String(decoding: cikti, as: UTF8.self)
}
