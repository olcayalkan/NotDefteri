import XCTest
@testable import NotDefteriCekirdek

/// Dış dosya yolunun ikinci inceleme bulguları: büyük fark, satır sonu sızması, boyut sınırı, kayıt süresi.
final class DisDosyaDenetimTestleri: XCTestCase {
    private var kok: URL!

    override func setUpWithError() throws {
        kok = FileManager.default.temporaryDirectory.appendingPathComponent("disdenetim-" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: kok, withIntermediateDirectories: true)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: kok) }

    private func belge(_ ham: String, enBuyuk: Int = 20_000_000) throws -> DisBelge {
        let url = kok.appendingPathComponent(UUID().uuidString + ".txt")
        try Data(ham.utf8).write(to: url)
        return try DisBelge(url: url, yaz: { try $0.write(to: $1) }, enBuyuk: enBuyuk)
    }

    private func disk(_ b: DisBelge) throws -> String { String(decoding: try Data(contentsOf: b.url), as: UTF8.self) }

    /// Yüklenen belgede `aranan`ın ardına harf ekler; kullanıcının yazımı gibi öznitelikler komşudan gelir.
    private func ekle(_ belge: NSMutableAttributedString, _ aranan: String, _ harf: String) {
        let r = (belge.string as NSString).range(of: aranan)
        guard r.location != NSNotFound else { return XCTFail("yok: \(aranan)") }
        let o = belge.attributes(at: NSMaxRange(r) - 1, effectiveRange: nil)
        belge.insert(NSAttributedString(string: harf, attributes: o), at: NSMaxRange(r))
    }

    /// Kanonik yazımdan farklı satırlar birbirinden 4000 satırdan uzakta.
    private func uzakYazimliMetin(_ n: Int = 5000) -> String {
        (0..<n).map { i in
            i % 500 == 10 ? "* madde \(i) __kalin__ _egik_" : "satir \(i) metni"
        }.joined(separator: "\n\n") + "\n"
    }

    // Bulgu 2
    func testBuyukBelgedeTekHarfUzakSatirlarinYaziminiBozmaz() {
        let asil = uzakYazimliMetin()
        let e = BicimliEsleme(asil: asil, klasor: kok)
        for hedef in ["satir 2200 metni", "madde 2510"] {
            let yeni = NSMutableAttributedString(attributedString: e.belge)
            ekle(yeni, hedef, "Q")
            let sonuc = e.kaydedilecek(yeni, ustbilgi: e.ustbilgi)
            let a = asil.components(separatedBy: "\n"), b = sonuc.components(separatedBy: "\n")
            XCTAssertEqual(a.count, b.count)
            XCTAssertEqual(zip(a, b).filter { $0 != $1 }.count, 1, "\(hedef): \(e.sonYol)")
            XCTAssertEqual(sonuc.replacingOccurrences(of: "Q", with: "").utf8.count, asil.utf8.count)
        }
    }

    func testBuyukBelgedeUzakIkiDuzenlemeVeSatirEkleme() {
        let asil = uzakYazimliMetin()
        let e = BicimliEsleme(asil: asil, klasor: kok)
        let yeni = NSMutableAttributedString(attributedString: e.belge)
        ekle(yeni, "satir 4700 metni", "Q")
        ekle(yeni, "satir 2200 metni", "\nara satir")
        ekle(yeni, "satir 5 metni", "Q")
        let beklenen = asil.replacingOccurrences(of: "satir 4700 metni", with: "satir 4700 metniQ")
            .replacingOccurrences(of: "satir 2200 metni", with: "satir 2200 metni\nara satir")
            .replacingOccurrences(of: "satir 5 metni", with: "satir 5 metniQ")
        XCTAssertTrue(e.kaydedilecek(yeni, ustbilgi: e.ustbilgi) == beklenen, e.sonYol)
    }

    func testUcYonluUzakFarklardaDokunulmayanSatirAsildir() {
        let taban = (0..<9000).map { "s\($0)\n" }.joined()
        let asil = taban.replacingOccurrences(of: "s10\n", with: "S10\n").replacingOccurrences(of: "s8000\n", with: "S8000\nek\n")
        let yeni = taban.replacingOccurrences(of: "s4000\n", with: "s4000x\n")
        for i in [BirlestirmeInceligi.satir, .karakter] {
            XCTAssertTrue(ucYonluBirlestir(asil: asil, taban: taban, yeni: yeni, incelik: i)
                == asil.replacingOccurrences(of: "s4000\n", with: "s4000x\n"))
        }
    }

    // Bulgu 3
    func testSilinenSatirinSonuYeniSatiraSizmaz() throws {
        let b = try belge("a\r\nb\nc\n")
        XCTAssertEqual(b.kaydet("b\nc\n"), .yazildi)
        XCTAssertEqual(b.kaydet("x\nb\nc\n"), .yazildi)
        XCTAssertEqual(try disk(b).debugDescription, "x\nb\nc\n".debugDescription)
        let c = try belge("a\r\nb\r\nc\n")
        XCTAssertEqual(c.kaydet("c\n"), .yazildi)
        XCTAssertEqual(c.kaydet("c\nd\n"), .yazildi)
        XCTAssertEqual(try disk(c).debugDescription, "c\nd\n".debugDescription)
    }

    func testAyriKayitlardaUzakDuzenlemeSatirSonlariniKaydirmaz() throws {
        let ham = (0..<5000).map { "satir \($0)" + ($0 % 3 == 0 ? "\r\n" : "\n") }.joined()
        let b = try belge(ham)
        let lf = ham.replacingOccurrences(of: "\r\n", with: "\n")
        let bir = lf.replacingOccurrences(of: "satir 10\n", with: "satir 10\nek\n")
        XCTAssertEqual(b.kaydet(bir), .yazildi)
        XCTAssertEqual(b.kaydet(bir.replacingOccurrences(of: "satir 4500\n", with: "satir 4500x\n")), .yazildi)
        let beklenen = ham.replacingOccurrences(of: "satir 10\n", with: "satir 10\nek\n")
            .replacingOccurrences(of: "satir 4500\r\n", with: "satir 4500x\r\n")
        XCTAssertTrue(try disk(b).utf8.elementsEqual(beklenen.utf8))
    }

    func testKayittanSonraGeriAlmaKarisikSonluDosyayiAslinaDondurur() throws {
        for ham in ["a\r\n\r\n\nb\n\r\nc", "a\r\nb\nc\rd\r\n", "x\r\nx\nx\r\nx\n", "tek\r\n"] {
            let b = try belge(ham)
            let lf = b.metin.gorunen
            for ara in ["", "y\n", String(lf.dropFirst(2)), lf + "son\n"] where ara != lf {
                XCTAssertEqual(b.kaydet(ara), .yazildi)
                XCTAssertEqual(b.kaydet(lf), .yazildi)
                XCTAssertEqual(try disk(b).debugDescription, ham.debugDescription)
            }
        }
        // Hepsi silinip yazılınca dosyanın kendi satır sonu sürer.
        let b = try belge("a\r\nb\r\n")
        XCTAssertEqual(b.kaydet(""), .yazildi)
        XCTAssertEqual(b.kaydet("yeni\nmetin\n"), .yazildi)
        XCTAssertEqual(try disk(b).debugDescription, "yeni\r\nmetin\r\n".debugDescription)
    }

    /// Swift String eşitliği NFC ile NFD'yi aynı sayar; kayıt baytlara bakmalı.
    func testYalnizHarfKodlamasiDegisenDuzenlemeKaydedilir() {
        let e = BicimliEsleme(asil: "bir\n\ncafe\u{301} x\n\nson\n", klasor: kok)
        let yeni = NSMutableAttributedString(attributedString: e.belge)
        let r = (yeni.string as NSString).range(of: "e\u{301}", options: .literal)
        yeni.replaceCharacters(in: r, with: NSAttributedString(string: "\u{e9}"))
        XCTAssertEqual(Array(e.kaydedilecek(yeni, ustbilgi: e.ustbilgi).utf8), Array("bir\n\ncaf\u{e9} x\n\nson\n".utf8))
    }

    // Bulgu 4
    func testDisaridaBuyuyenDosyaBellegeOkunmaz() throws {
        let b = try belge("kisa\n", enBuyuk: 1000)
        try Data(repeating: 65, count: 5000).write(to: b.url)
        guard case .okunamadi = b.diskHali() else { return XCTFail("\(b.diskHali())") }
        guard case .hata = b.kaydet("benim\n") else { return XCTFail() }
        XCTAssertEqual(try Data(contentsOf: b.url).count, 5000)
    }

    // Bulgu 7
    func testBuyukMarkdowndaTekHarfKaydiHizli() {
        let sozcuk = ["alfa", "**beta**", "gamma", "*delta*", "`kod`"]
        var asil = ""
        for i in 0..<7000 {
            let sozler: [String] = (0..<12).map { (j: Int) -> String in sozcuk[(i * 7 + j * 3) % 5] }
            asil += "## Bölüm \(i)\n\nSatır \(i): " + sozler.joined(separator: " ") + "\n\n"
        }
        let e = BicimliEsleme(asil: asil, klasor: kok)
        for hedefler in [["Satır 3500: "], ["Satır 10: ", "Satır 3500: ", "Satır 6990: "]] {
            let yeni = NSMutableAttributedString(attributedString: e.belge)
            for h in hedefler { ekle(yeni, h, "Q") }
            let t = Date()
            let sonuc = e.kaydedilecek(yeni, ustbilgi: e.ustbilgi)
            let sure = Date().timeIntervalSince(t)
            print("OLCUM kayit \(hedefler.count) yer: \(sure) sn, yol \(e.sonYol)")
            XCTAssertLessThan(sure, 3)
            var beklenen = asil
            for h in hedefler { beklenen = beklenen.replacingOccurrences(of: h, with: h + "Q") }
            XCTAssertTrue(sonuc == beklenen)
        }
    }

    // Ek stres: büyük listede tek harf değişikliği hızlı ve yalnız o satırı değiştirmeli.
    func testCokListeMaddesindeTekHarfHizli() {
        let asil = (0..<5000).map { "* madde \($0)" }.joined(separator: "\n") + "\n"
        let e = BicimliEsleme(asil: asil, klasor: kok)
        let yeni = NSMutableAttributedString(attributedString: e.belge)
        ekle(yeni, "madde 2500", "Q")
        let t = Date()
        let sonuc = e.kaydedilecek(yeni, ustbilgi: e.ustbilgi)
        let sure = Date().timeIntervalSince(t)
        print("OLCUM liste 5000: \(sure) sn, yol \(e.sonYol)")
        XCTAssertLessThan(sure, 3)
        let beklenen = asil.replacingOccurrences(of: "madde 2500\n", with: "madde 2500Q\n")
        XCTAssertTrue(sonuc == beklenen, "\(e.sonYol)")
    }

    func testKodTabloVeUyariDuzenlemeleri() {
        let asil = "giriş satırı\n\n```swift\nlet kod = 1\n```\n\n| a | b |\n|---|---|\n| hucre | deger |\n\n> [!💡 sarı] uyarı metni\n\n* madde __eski__\n"
        let e = BicimliEsleme(asil: asil, klasor: kok)
        let yeni = NSMutableAttributedString(attributedString: e.belge)
        ekle(yeni, "let kod = 1", "2")
        ekle(yeni, "hucre", "Q")
        ekle(yeni, "uyarı metni", "Q")
        let sonuc = e.kaydedilecek(yeni, ustbilgi: e.ustbilgi)
        let beklenen = asil.replacingOccurrences(of: "let kod = 1", with: "let kod = 12")
            .replacingOccurrences(of: "hucre", with: "hucreQ")
            .replacingOccurrences(of: "uyarı metni", with: "uyarı metniQ")
        XCTAssertTrue(sonuc == beklenen, "\(e.sonYol): \(sonuc.debugDescription)")
    }

    func testBasVeSonaEklemeYazimiKorur() {
        let asil = "ilk satır\n* madde __kalin__\nson satır\n"
        let e = BicimliEsleme(asil: asil, klasor: kok)
        let yeni = NSMutableAttributedString(attributedString: e.belge)
        yeni.insert(NSAttributedString(string: "baş\n", attributes: yeni.attributes(at: 0, effectiveRange: nil)), at: 0)
        let son = yeni.length
        yeni.insert(NSAttributedString(string: "son ek\n", attributes: yeni.attributes(at: son - 1, effectiveRange: nil)), at: son)
        let sonuc = e.kaydedilecek(yeni, ustbilgi: e.ustbilgi)
        XCTAssertTrue(sonuc == "baş\n" + asil + "son ek\n", "\(e.sonYol): \(sonuc.debugDescription)")
    }

    func testOrtadanBinSatirSilmeDigerYazimlariKorur() {
        let satirlar = (0..<3000).map { i in
            i % 97 == 0 ? "* madde \(i) __kalin__" : "satir \(i) metni"
        }
        let asil = satirlar.joined(separator: "\n") + "\n"
        let e = BicimliEsleme(asil: asil, klasor: kok)
        let yeni = NSMutableAttributedString(attributedString: e.belge)
        let ns = yeni.string as NSString
        let bas = ns.range(of: "satir 1000 metni\n").location
        let son = ns.range(of: "satir 2000 metni\n").location
        XCTAssertNotEqual(bas, NSNotFound)
        XCTAssertNotEqual(son, NSNotFound)
        guard bas != NSNotFound, son != NSNotFound, bas < son else { return }
        yeni.deleteCharacters(in: NSRange(location: bas, length: son - bas))
        let sonuc = e.kaydedilecek(yeni, ustbilgi: e.ustbilgi)
        let beklenen = satirlar[0..<1000].joined(separator: "\n") + "\n"
            + satirlar[2000..<3000].joined(separator: "\n") + "\n"
        XCTAssertTrue(sonuc == beklenen, "\(e.sonYol)")
    }

    func testYalnizKalinOzNitelikDegisikligiYazilir() {
        let satirlar = (0..<300).map { i in
            if i == 11 { return "* madde __vurgu__" }
            if i == 150 { return "hedef kelime" }
            return "satir \(i) metni"
        }
        let asil = satirlar.joined(separator: "\n") + "\n"
        let e = BicimliEsleme(asil: asil, klasor: kok)
        let yeni = NSMutableAttributedString(attributedString: e.belge)
        let r = (yeni.string as NSString).range(of: "hedef kelime")
        XCTAssertNotEqual(r.location, NSNotFound)
        guard r.location != NSNotFound else { return }
        yeni.addAttribute(kKalinAnahtari, value: true, range: r)
        let sonuc = e.kaydedilecek(yeni, ustbilgi: e.ustbilgi)
        let beklenen = asil.replacingOccurrences(of: "hedef kelime", with: "**hedef kelime**")
        XCTAssertTrue(sonuc == beklenen, "\(e.sonYol): \(sonuc.debugDescription)")
    }

    func testYuzAyniParagraftaSilmeVeDegisiklik() {
        let tekrar = "tekrar eden paragraf\n\n"
        let asil = "başlangıç\n\n" + String(repeating: tekrar, count: 100) + "bitiş\n"
        do {
            let e = BicimliEsleme(asil: asil, klasor: kok)
            let yeni = NSMutableAttributedString(attributedString: e.belge)
            let ns = yeni.string as NSString
            let ilk = ns.range(of: "tekrar eden paragraf")
            XCTAssertNotEqual(ilk.location, NSNotFound)
            guard ilk.location != NSNotFound else { return }
            let kalan = NSRange(location: NSMaxRange(ilk), length: ns.length - NSMaxRange(ilk))
            let ikinci = ns.range(of: "tekrar eden paragraf", options: [], range: kalan)
            XCTAssertNotEqual(ikinci.location, NSNotFound)
            guard ikinci.location != NSNotFound else { return }
            yeni.deleteCharacters(in: NSRange(location: ilk.location, length: ikinci.location - ilk.location))
            let sonuc = e.kaydedilecek(yeni, ustbilgi: e.ustbilgi)
            let beklenen = "başlangıç\n\n" + String(repeating: tekrar, count: 99) + "bitiş\n"
            XCTAssertTrue(sonuc == beklenen, "silme \(e.sonYol): \(sonuc.debugDescription)")
        }
        do {
            let e = BicimliEsleme(asil: asil, klasor: kok)
            let yeni = NSMutableAttributedString(attributedString: e.belge)
            ekle(yeni, "tekrar eden paragraf", "Q")
            let sonuc = e.kaydedilecek(yeni, ustbilgi: e.ustbilgi)
            let beklenen = "başlangıç\n\n" + "tekrar eden paragrafQ\n\n" + String(repeating: tekrar, count: 99) + "bitiş\n"
            XCTAssertTrue(sonuc == beklenen, "değişiklik \(e.sonYol): \(sonuc.debugDescription)")
        }
    }

    func testRastgeleDuzenlemelerKanonikEsit() {
        var parcalar: [String] = []
        for i in 0..<6 {
            parcalar.append("## Baslik \(i)\n\nSatir \(i): **kalin** ve *egik* ve `kod`.\n\n* madde \(i)\n- madde \(i)\n\n> alinti \(i)\n\nDuz paragraf \(i).")
        }
        let asil = parcalar.joined(separator: "\n\n") + "\n"
        let e = BicimliEsleme(asil: asil, klasor: kok)
        var r = DenetimRastgele(durum: 0x5EED_1234_ABCD_9876)
        for tur in 0..<50 {
            let yeni = NSMutableAttributedString(attributedString: e.belge)
            for _ in 0..<4 {
                let uzunluk = (yeni.string as NSString).length
                if uzunluk == 0 || r.altinda(100) < 35 {
                    let ekler = ["a", "Q", " ", "\n", "*", "#", "`", "**x**"]
                    let eklenecek = ekler[r.altinda(ekler.count)]
                    let konum = r.altinda(uzunluk + 1)
                    let oznitelik: [NSAttributedString.Key: Any]
                    if uzunluk == 0 {
                        oznitelik = [:]
                    } else if konum == uzunluk {
                        oznitelik = yeni.attributes(at: konum - 1, effectiveRange: nil)
                    } else {
                        oznitelik = yeni.attributes(at: konum, effectiveRange: nil)
                    }
                    yeni.insert(NSAttributedString(string: eklenecek, attributes: oznitelik), at: konum)
                } else {
                    let bas = r.altinda(uzunluk)
                    let uzun = 1 + r.altinda(min(4, uzunluk - bas))
                    yeni.deleteCharacters(in: NSRange(location: bas, length: uzun))
                }
            }
            let beklenen = kanonikGovde(yeni)
            let beklenenSonra = kanonikMetin(beklenen)
            let sonuc = e.kaydedilecek(yeni, ustbilgi: e.ustbilgi)
            let cozulen = markdowndenAttributedStringUret(sonuc, taban: kok)
            let geldi = kanonikGovde(cozulen)
            if let mutable = cozulen as? NSMutableAttributedString {
                mutable.deleteCharacters(in: NSRange(location: 0, length: mutable.length))
            }
            XCTAssertTrue(geldi == beklenen || geldi == beklenenSonra,
                          "tur \(tur), yol \(e.sonYol):\nham: \(sonuc.debugDescription)\nbeklenen: \(beklenen.debugDescription)\ngelen: \(geldi.debugDescription)")
            if geldi != beklenen, geldi != beklenenSonra { break }
        }
    }

    private func kanonikMetin(_ metin: String) -> String {
        let (cozulen, _) = markdownuParcaliAyristir(metin, taban: kok)
        defer { cozulen.deleteCharacters(in: NSRange(location: 0, length: cozulen.length)) }
        return kanonikGovde(cozulen)
    }

    private func kanonikGovde(_ belge: NSAttributedString) -> String {
        let kopya = NSMutableAttributedString(attributedString: belge)
        defer { kopya.deleteCharacters(in: NSRange(location: 0, length: kopya.length)) }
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
}

private struct DenetimRastgele {
    var durum: UInt64

    mutating func sonraki() -> UInt64 {
        durum = durum &* 6364136223846793005 &+ 1442695040888963407
        return durum
    }

    mutating func altinda(_ ust: Int) -> Int {
        guard ust > 0 else { return 0 }
        return Int(sonraki() % UInt64(ust))
    }
}
