import XCTest
@testable import NotDefteriCekirdek

final class DisDosyaTestleri: XCTestCase {
    private let fm = FileManager.default
    private var kok: URL!

    override func setUpWithError() throws {
        try super.setUpWithError()
        kok = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("disdosya-test-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: kok, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? fm.removeItem(at: kok)
        try super.tearDownWithError()
    }

    private func baytAyni(_ a: String, _ b: String) -> Bool {
        a.utf8.elementsEqual(b.utf8)
    }

    private func kodlaHam(_ kodlama: DisMetin.Kodlama, _ ham: String) -> Data {
        DisMetin(kodlama: kodlama, ham: ham).kodla(ham)
    }

    private func dosya(_ ad: String, _ veri: Data) throws -> URL {
        let url = kok.appendingPathComponent(ad)
        try veri.write(to: url)
        return url
    }

    private func kaydetKapani(_ sayac: UnsafeMutablePointer<Int>, hata: Error? = nil) -> (Data, URL) throws -> Void {
        return { veri, url in
            sayac.pointee += 1
            if let hata { throw hata }
            try veri.write(to: url)
        }
    }

    // MARK: DisMetin

    func testDisMetinCozKodlaYuvarlak() throws {
        let ornekler: [(Data, DisMetin.Kodlama, String)] = [
            (Data(), .utf8, ""),
            (Data([0xEF, 0xBB, 0xBF]), .utf8BOM, ""),
            (Data([0xFF, 0xFE]), .utf16LE, ""),
            (Data([0xFE, 0xFF]), .utf16BE, ""),
            (Data("merhaba dünya\n".utf8), .utf8, "merhaba dünya\n"),
            (Data([0xEF, 0xBB, 0xBF]) + Data("a\r\nb\rc\n".utf8), .utf8BOM, "a\r\nb\rc\n"),
            (kodlaHam(.utf16LE, "a\r\nb\rc\n"), .utf16LE, "a\r\nb\rc\n"),
            (kodlaHam(.utf16BE, "a\r\nb\rc\n"), .utf16BE, "a\r\nb\rc\n"),
            (kodlaHam(.utf16LE, "ğüşıöç 😀\n"), .utf16LE, "ğüşıöç 😀\n"),
            (kodlaHam(.utf16BE, "ğüşıöç 😀\n"), .utf16BE, "ğüşıöç 😀\n")
        ]
        for (veri, kodlama, ham) in ornekler {
            let cozulen = try DisMetin.coz(veri)
            XCTAssertEqual(cozulen.kodlama, kodlama)
            XCTAssertTrue(baytAyni(cozulen.ham, ham))
            XCTAssertEqual(cozulen.kodla(cozulen.ham), veri)
        }
    }

    func testDisMetinGorunenYalnizCrLfVeCrDegistirir() {
        let metin = DisMetin(kodlama: .utf8, ham: "a\r\nb\rc\nd\u{2028}e\u{2029}f\u{000B}g\u{000C}h\u{0085}i")
        XCTAssertTrue(baytAyni(metin.gorunen, "a\nb\nc\nd\u{2028}e\u{2029}f\u{000B}g\u{000C}h\u{0085}i"))
    }

    func testDisMetinNfdBaytDuzeyindeKorunur() throws {
        let nfd = "e\u{0301}"
        let nfc = "\u{00E9}"
        let veri = Data(nfd.utf8)
        let cozulen = try DisMetin.coz(veri)
        XCTAssertEqual(cozulen.kodla(cozulen.ham), veri)
        let diger = DisMetin(kodlama: .utf8, ham: nfc)
        XCTAssertNotEqual(cozulen, diger)
        XCTAssertEqual(cozulen, DisMetin(kodlama: .utf8, ham: nfd))
    }

    func testDisMetinHatalari() {
        let kotuUtf8 = Data([0xC3, 0x28])
        XCTAssertThrowsError(try DisMetin.coz(kotuUtf8)) { hata in
            XCTAssertEqual(hata as? DisDosyaHatasi, .kodlamaTaninmadi)
            XCTAssertTrue((hata as? DisDosyaHatasi)?.errorDescription?.contains("UTF-8") == true)
            XCTAssertTrue((hata as? DisDosyaHatasi)?.errorDescription?.contains("UTF-16") == true)
            XCTAssertTrue((hata as? DisDosyaHatasi)?.errorDescription?.contains("dokunulmadı") == true)
        }
        let nul = Data([0x41, 0x00, 0x42])
        XCTAssertThrowsError(try DisMetin.coz(nul)) { hata in
            XCTAssertEqual(hata as? DisDosyaHatasi, .metinDegil)
        }
        let utf32 = Data([0xFF, 0xFE, 0x00, 0x00, 0x41, 0x00, 0x00, 0x00])
        XCTAssertThrowsError(try DisMetin.coz(utf32)) { hata in
            XCTAssertEqual(hata as? DisDosyaHatasi, .kodlamaTaninmadi)
        }
        let tekBaytUtf16 = Data([0xFF, 0xFE, 0x61])
        XCTAssertThrowsError(try DisMetin.coz(tekBaytUtf16)) { hata in
            XCTAssertEqual(hata as? DisDosyaHatasi, .kodlamaTaninmadi)
        }
        let tekSurrogate = Data([0xFF, 0xFE, 0x00, 0xD8])
        XCTAssertThrowsError(try DisMetin.coz(tekSurrogate)) { hata in
            XCTAssertEqual(hata as? DisDosyaHatasi, .kodlamaTaninmadi)
        }
        let nulUtf16 = Data([0xFF, 0xFE, 0x41, 0x00, 0x00, 0x00])
        XCTAssertThrowsError(try DisMetin.coz(nulUtf16)) { hata in
            XCTAssertEqual(hata as? DisDosyaHatasi, .metinDegil)
        }
        // Geçersiz UTF-8 devam baytı, aşırı uzun kodlama, surrogate kodlaması
        for veri in [Data([0x80]), Data([0xE0, 0x80, 0x80]), Data([0xED, 0xA0, 0x80]),
                     Data([0xF4, 0x90, 0x80, 0x80])] {
            XCTAssertThrowsError(try DisMetin.coz(veri))
        }
    }

    // MARK: MetinBirlestirme

    func testSatirSonlariDegismeyenBaytBaytAyni() {
        let ornekler = ["", "a", "a\n", "a\r\nb\rc\n", "a\r\n\r\nb\n", "a\n\n", "a\r\nb"]
        for asil in ornekler {
            let gorunen = DisMetin(kodlama: .utf8, ham: asil).gorunen
            XCTAssertTrue(baytAyni(satirSonlariniKoru(asil: asil, yeni: gorunen), asil),
                          "değişmeyen: \(asil.debugDescription)")
        }
        let karisik = "bir\r\niki\nüç\rson\r\n"
        XCTAssertTrue(baytAyni(satirSonlariniKoru(asil: karisik, yeni: "bir\niki\nüç\nson\n"), karisik))
    }

    func testSatirSonlariTekDegisiklikteYalnizOSatiriDegistirir() {
        let ornekler: [(String, String, String)] = [
            ("abc\ndef\n", "abc\nXef\n", "abc\nXef\n"),
            ("abc\r\ndef\r\n", "abc\nXef\n", "abc\r\nXef\r\n"),
            ("abc\rdef\r", "abc\nXef\n", "abc\rXef\r"),
            ("abc\r\ndef\nghi\rson", "abc\nXef\nghi\nson", "abc\r\nXef\nghi\rson")
        ]
        for (asil, yeni, beklenen) in ornekler {
            XCTAssertTrue(baytAyni(satirSonlariniKoru(asil: asil, yeni: yeni), beklenen),
                          "\(asil.debugDescription) -> \(yeni.debugDescription)")
        }
    }

    func testSatirSonlariEklemeSilmeBasVeSon() {
        XCTAssertEqual(satirSonlariniKoru(asil: "a\r\nb\r\n", yeni: "yeni\na\nb\n"), "yeni\r\na\r\nb\r\n")
        XCTAssertEqual(satirSonlariniKoru(asil: "a\r\nb\r\n", yeni: "a\nb\nyeni\n"), "a\r\nb\r\nyeni\r\n")
        XCTAssertEqual(satirSonlariniKoru(asil: "a\r\nb\r\n", yeni: "a\n"), "a\r\n")
        XCTAssertEqual(satirSonlariniKoru(asil: "a\r\nb\r\n", yeni: ""), "")
        XCTAssertEqual(satirSonlariniKoru(asil: "a\nb\nc\n", yeni: "b\n"), "b\n")
        XCTAssertEqual(satirSonlariniKoru(asil: "a\r\nb\r\n", yeni: "a\nb"), "a\r\nb")
        XCTAssertEqual(satirSonlariniKoru(asil: "a\r\nb", yeni: "a\nb\n"), "a\r\nb\r\n")
        XCTAssertEqual(satirSonlariniKoru(asil: "a\nb", yeni: "a\nb\nc\n"), "a\nb\nc\n")
    }

    func testSatirSonlariCogunlukVeSonsuzSatir() {
        XCTAssertEqual(satirSonlariniKoru(asil: "a\r\nb\r\nc\r\n", yeni: "a\nc\n"), "a\r\nc\r\n")
        XCTAssertEqual(satirSonlariniKoru(asil: "a\r\nb\r\nc\n", yeni: "a\nb\nc\nd\n"), "a\r\nb\r\nc\nd\r\n")
        XCTAssertEqual(satirSonlariniKoru(asil: "a\rb\rc\r", yeni: "a\nb\nc\nd\n"), "a\rb\rc\rd\r")
        XCTAssertEqual(satirSonlariniKoru(asil: "a\r\nb\r\n", yeni: "a\nb\nc"), "a\r\nb\r\nc")
        XCTAssertEqual(satirSonlariniKoru(asil: "a\nb", yeni: "a\nb\nc\nd\n"), "a\nb\nc\nd\n")
    }

    func testSatirSonlariBuyukDosyadaHizli() {
        let satirlar = (0..<20_000).map { "satır numarası \($0) içerik\n" }
        let asil = satirlar.joined()
        var yeniSatirlar = satirlar
        yeniSatirlar[10_000] = "satır numarası 10000 içXerik\n"
        let yeni = yeniSatirlar.joined()
        let baslangic = Date()
        let sonuc = satirSonlariniKoru(asil: asil, yeni: yeni)
        let gecen = Date().timeIntervalSince(baslangic)
        XCTAssertTrue(baytAyni(sonuc, yeni))
        XCTAssertLessThan(gecen, 1.0, "20.000 satırlık değişiklik \(gecen) sn sürdü")
    }

    func testUcYonluTemelDurumlar() {
        XCTAssertEqual(ucYonluBirlestir(asil: "a\n", taban: "a\n", yeni: "b\n", incelik: .satir), "b\n")
        XCTAssertEqual(ucYonluBirlestir(asil: "a\n", taban: "b\n", yeni: "b\n", incelik: .karakter), "a\n")
        XCTAssertEqual(ucYonluBirlestir(asil: "A\nb\nc\n", taban: "a\nb\nc\n",
                                        yeni: "a\nb\nC\n", incelik: .satir), "A\nb\nC\n")
        XCTAssertEqual(ucYonluBirlestir(asil: "a\nb\nc\n", taban: "a\nb\nc\n",
                                        yeni: "yeni\na\nb\nc\n", incelik: .satir), "yeni\na\nb\nc\n")
        XCTAssertEqual(ucYonluBirlestir(asil: "a\nb\nc\n", taban: "a\nb\nc\n",
                                        yeni: "a\nb\nc\nyeni\n", incelik: .satir), "a\nb\nc\nyeni\n")
        XCTAssertTrue(baytAyni(ucYonluBirlestir(asil: "e\u{0301}\n", taban: "e\u{0301}\n",
                                                yeni: "x\n", incelik: .karakter), "x\n"))
        XCTAssertTrue(baytAyni(ucYonluBirlestir(asil: "e\u{0301}\n", taban: "x\n",
                                                yeni: "x\n", incelik: .karakter), "e\u{0301}\n"))
    }

    func testUcYonluCatismaSatirVeKarakter() {
        XCTAssertEqual(ucYonluBirlestir(asil: "b\n", taban: "a\n", yeni: "c\n", incelik: .satir), "c\n")
        XCTAssertEqual(ucYonluBirlestir(asil: "Xbc\n", taban: "abc\n", yeni: "abQc\n", incelik: .karakter),
                       "XbQc\n")
        XCTAssertEqual(ucYonluBirlestir(asil: "Xbc\n", taban: "abc\n", yeni: "aYc\n", incelik: .karakter),
                       "XYc\n")
        XCTAssertEqual(ucYonluBirlestir(asil: "zzz\n", taban: "abc\n", yeni: "abQc\n", incelik: .karakter),
                       "abQc\n")
        XCTAssertEqual(ucYonluBirlestir(asil: "Xbc\n", taban: "abc\n", yeni: "abQc\nyeni\n", incelik: .karakter),
                       "XbQc\nyeni\n")
        XCTAssertEqual(ucYonluBirlestir(asil: "b1\nb2\n", taban: "a1\na2\n",
                                        yeni: "y1\ny2\n", incelik: .satir), "y1\ny2\n")
        XCTAssertEqual(ucYonluBirlestir(asil: "b1\nb2\n", taban: "a1\na2\n",
                                        yeni: "y1\ny2\n", incelik: .karakter), "y1\ny2\n")
    }

    // MARK: DisBelge

    func testDisBelgeSabitKaydetmedeYazCagrilmaz() throws {
        let ornekler: [(String, DisMetin.Kodlama)] = [
            ("abc\ndef\n", .utf8), ("abc\r\ndef\r\n", .utf8), ("abc\rdef\r", .utf8),
            ("abc\r\ndef\nghi\r", .utf8), ("abc\ndef", .utf8), ("abc\r\ndef", .utf8),
            ("abc\ndef\n", .utf8BOM), ("abc\r\ndef\r\n", .utf8BOM),
            ("abc\ndef\n", .utf16LE), ("abc\r\ndef\r\n", .utf16LE),
            ("abc\ndef\n", .utf16BE), ("abc\r\ndef\r\n", .utf16BE),
            ("abc\ndef", .utf16LE)
        ]
        for (ham, kodlama) in ornekler {
            let url = try dosya("sabit-\(UUID().uuidString).txt", kodlaHam(kodlama, ham))
            var sayac = 0
            let belge = try DisBelge(url: url, yaz: kaydetKapani(&sayac))
            let gorunen = belge.metin.gorunen
            XCTAssertEqual(belge.kaydet(gorunen), .gerekmedi)
            XCTAssertEqual(sayac, 0, "\(kodlama) \(ham.debugDescription) yazılmamalıydı")
            XCTAssertEqual(try Data(contentsOf: url), kodlaHam(kodlama, ham))
        }
    }

    func testDisBelgeTekHarfDegisikligiBaytlardaYalnizOHarf() throws {
        let ornekler: [(String, DisMetin.Kodlama)] = [
            ("abc\ndef\n", .utf8), ("abc\r\ndef\r\n", .utf8), ("abc\rdef\r", .utf8),
            ("abc\r\ndef\nghi\r", .utf8), ("abc\ndef", .utf8BOM), ("abc\r\ndef\r\n", .utf8BOM),
            ("abc\ndef\n", .utf16LE), ("abc\r\ndef\r\n", .utf16BE), ("abc\ndef", .utf16LE)
        ]
        for (ham, kodlama) in ornekler {
            let eski = kodlaHam(kodlama, ham)
            let url = try dosya("harf-\(UUID().uuidString).txt", eski)
            var sayac = 0
            let belge = try DisBelge(url: url, yaz: kaydetKapani(&sayac))
            let cozulen = try DisMetin.coz(eski)
            let yeniLF = cozulen.gorunen.replacingOccurrences(of: "abc", with: "Xbc")
            XCTAssertEqual(belge.kaydet(yeniLF), .yazildi)
            XCTAssertEqual(sayac, 1)
            let yeni = try Data(contentsOf: url)
            let farklar = zip(eski, yeni).filter { $0 != $1 }
            XCTAssertEqual(eski.count, yeni.count)
            XCTAssertEqual(farklar.count, 1, "\(kodlama) \(ham.debugDescription): \(Array(yeni))")
            XCTAssertEqual(yeni, belge.kodlaSatiriTestIcin(asil: ham, yeni: yeniLF, kodlama: kodlama))
        }
    }

    func testDisBelgeDisDegisiklikOnayVeSilme() throws {
        let url = try dosya("dis.txt", Data("ilk\n".utf8))
        var sayac = 0
        let belge = try DisBelge(url: url) { veri, hedef in
            sayac += 1
            try veri.write(to: hedef)
        }
        let dis1 = Data("disaridan1\n".utf8)
        try dis1.write(to: url)
        XCTAssertEqual(belge.kaydet("bizim\n"), .disaridaDegisti(dis1))
        XCTAssertEqual(sayac, 0)
        XCTAssertEqual(try Data(contentsOf: url), dis1)

        let dis2 = Data("disaridan2\n".utf8)
        try dis2.write(to: url)
        XCTAssertEqual(belge.kaydet("bizim\n", onaylananDis: dis1), .disaridaDegisti(dis2))
        XCTAssertEqual(sayac, 0)

        XCTAssertEqual(belge.kaydet("bizim\n", onaylananDis: dis2), .yazildi)
        XCTAssertEqual(sayac, 1)
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "bizim\n")
        XCTAssertEqual(belge.sonBaytlar, Data("bizim\n".utf8))
        XCTAssertTrue(baytAyni(belge.metin.ham, "ilk\n"))

        let eskiSon = belge.sonBaytlar
        try fm.removeItem(at: url)
        XCTAssertEqual(belge.kaydet("bizim\n"), .silinmis)
        XCTAssertEqual(belge.sonBaytlar, eskiSon)
        XCTAssertEqual(sayac, 1)
        XCTAssertEqual(belge.kaydet("bizim\n", yenidenOlustur: true), .yazildi)
        XCTAssertEqual(sayac, 2)
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "bizim\n")

        try fm.removeItem(at: url)
        XCTAssertEqual(belge.kaydet("yeni\n"), .silinmis)
        XCTAssertEqual(belge.kaydet("yeni\n", yenidenOlustur: true), .yazildi)
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "yeni\n")
    }

    func testDisBelgeDisAyniBaytaUlasmissaYazmadanBenimser() throws {
        let url = try dosya("ayni-bayt.txt", Data("ilk\n".utf8))
        var sayac = 0
        let belge = try DisBelge(url: url, yaz: kaydetKapani(&sayac))
        let dis = Data("hedef\n".utf8)
        try dis.write(to: url)
        XCTAssertEqual(belge.kaydet("hedef\n"), .gerekmedi)
        XCTAssertEqual(sayac, 0)
        XCTAssertEqual(belge.sonBaytlar, dis)
        XCTAssertTrue(baytAyni(belge.metin.ham, "ilk\n"))
        XCTAssertEqual(belge.diskHali(), .ayni)
    }

    func testDisBelgeCrlfSilmeGeriAlmaBaytBaytAsil() throws {
        let asil = Data("a\r\nb\r\n".utf8)
        let url = try dosya("crlf.txt", asil)
        var sayac = 0
        let belge = try DisBelge(url: url, yaz: kaydetKapani(&sayac))
        XCTAssertEqual(belge.kaydet("a\n"), .yazildi)
        XCTAssertEqual(try Data(contentsOf: url), Data("a\r\n".utf8))
        XCTAssertTrue(baytAyni(belge.metin.ham, "a\r\nb\r\n"))
        XCTAssertEqual(belge.kaydet("a\nb\n"), .yazildi)
        XCTAssertEqual(try Data(contentsOf: url), asil)
        XCTAssertTrue(baytAyni(belge.metin.ham, "a\r\nb\r\n"))
        XCTAssertEqual(belge.kaydet("a\n"), .yazildi)
        XCTAssertEqual(try Data(contentsOf: url), Data("a\r\n".utf8))
        try belge.yenidenYukle()
        XCTAssertTrue(baytAyni(belge.metin.ham, "a\r\n"))
        XCTAssertEqual(belge.sonBaytlar, Data("a\r\n".utf8))
    }

    func testDisBelgeYazmaHatasiDurumuDegistirmez() throws {
        let url = try dosya("hata.txt", Data("ilk\n".utf8))
        var sayac = 0
        var hata: Error? = NSError(domain: "test", code: 7,
                                   userInfo: [NSLocalizedDescriptionKey: "disk dolu"])
        let belge = try DisBelge(url: url) { veri, hedef in
            sayac += 1
            if let hata { throw hata }
            try veri.write(to: hedef)
        }
        let ilkMetin = belge.metin
        let ilkBayt = belge.sonBaytlar
        guard case .hata(let mesaj) = belge.kaydet("yeni\n") else {
            return XCTFail("hata beklenirdi")
        }
        XCTAssertTrue(mesaj.contains("disk dolu"))
        XCTAssertTrue(belge.metin == ilkMetin)
        XCTAssertEqual(belge.sonBaytlar, ilkBayt)
        XCTAssertEqual(try Data(contentsOf: url), Data("ilk\n".utf8))
        hata = nil
        XCTAssertEqual(belge.kaydet("yeni\n"), .yazildi)
        XCTAssertEqual(sayac, 2)
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "yeni\n")
    }

    func testDisBelgeDiskHaliVeYenidenYukle() throws {
        let url = try dosya("yenile.txt", Data("abc\n".utf8))
        var sayac = 0
        let belge = try DisBelge(url: url, yaz: kaydetKapani(&sayac))
        XCTAssertEqual(belge.diskHali(), .ayni)
        let dis = Data("dış\r\n".utf8)
        try dis.write(to: url)
        XCTAssertEqual(belge.diskHali(), .degisti(dis))
        try belge.yenidenYukle()
        XCTAssertEqual(belge.sonBaytlar, dis)
        XCTAssertTrue(baytAyni(belge.metin.ham, "dış\r\n"))
        XCTAssertEqual(belge.diskHali(), .ayni)
        try Data([0xFF]).write(to: url)
        XCTAssertThrowsError(try belge.yenidenYukle())
        XCTAssertEqual(belge.sonBaytlar, dis)
        XCTAssertTrue(baytAyni(belge.metin.ham, "dış\r\n"))
        try fm.removeItem(at: url)
        XCTAssertEqual(belge.diskHali(), .yok)
        XCTAssertThrowsError(try belge.yenidenYukle()) { hata in
            XCTAssertEqual(hata as? DisDosyaHatasi, .bulunamadi)
        }
        XCTAssertEqual(belge.sonBaytlar, dis)
    }

    func testDisBelgeDosyaTuruBoyutVeBaglar() throws {
        let klasor = kok.appendingPathComponent("klasor")
        try fm.createDirectory(at: klasor, withIntermediateDirectories: true)
        XCTAssertThrowsError(try DisBelge(url: klasor) { _, _ in }) { hata in
            XCTAssertEqual(hata as? DisDosyaHatasi, .siradanDosyaDegil)
        }

        let fifo = kok.appendingPathComponent("boru")
        let mkfifo = Process()
        mkfifo.executableURL = URL(fileURLWithPath: "/usr/bin/mkfifo")
        mkfifo.arguments = [fifo.path]
        try mkfifo.run()
        mkfifo.waitUntilExit()
        XCTAssertEqual(mkfifo.terminationStatus, 0)
        XCTAssertThrowsError(try DisBelge(url: fifo) { _, _ in }) { hata in
            XCTAssertEqual(hata as? DisDosyaHatasi, .siradanDosyaDegil)
        }

        let buyuk = try dosya("buyuk.txt", Data(repeating: 65, count: 100))
        XCTAssertThrowsError(try DisBelge(url: buyuk, yaz: { _, _ in }, enBuyuk: 10)) { hata in
            XCTAssertEqual(hata as? DisDosyaHatasi, .cokBuyuk)
        }

        let hedef = try dosya("hedef.txt", Data("bağlantı\n".utf8))
        let bag = kok.appendingPathComponent("bag.txt")
        try fm.createSymbolicLink(at: bag, withDestinationURL: hedef)
        let belge = try DisBelge(url: bag) { veri, url in try veri.write(to: url) }
        XCTAssertEqual(belge.url.path, bag.path)
        XCTAssertTrue(baytAyni(belge.metin.ham, "bağlantı\n"))

        let kopuk = kok.appendingPathComponent("kopuk.txt")
        try fm.createSymbolicLink(at: kopuk, withDestinationURL: kok.appendingPathComponent("yok.txt"))
        XCTAssertThrowsError(try DisBelge(url: kopuk) { _, _ in }) { hata in
            XCTAssertEqual(hata as? DisDosyaHatasi, .bulunamadi)
        }
        XCTAssertThrowsError(try DisBelge(url: kok.appendingPathComponent("hic.txt")) { _, _ in }) { hata in
            XCTAssertEqual(hata as? DisDosyaHatasi, .bulunamadi)
        }
        XCTAssertThrowsError(try DisBelge(url: fifo, yaz: { _, _ in }, enBuyuk: 1)) { hata in
            XCTAssertEqual(hata as? DisDosyaHatasi, .siradanDosyaDegil)
        }
    }

    func testDisBelgeKotuKodlamalarReddedilir() throws {
        let ornekler: [(Data, DisDosyaHatasi)] = [
            (Data([0xC3, 0x28]), .kodlamaTaninmadi),
            (Data([0x41, 0x00, 0x42]), .metinDegil),
            (Data([0xFF, 0xFE, 0x00, 0x00, 0x41, 0x00, 0x00, 0x00]), .kodlamaTaninmadi),
            (Data([0xFF, 0xFE, 0x61]), .kodlamaTaninmadi),
            (Data([0xFE, 0xFF, 0x00]), .kodlamaTaninmadi)
        ]
        for (veri, beklenen) in ornekler {
            let url = try dosya("kotu-\(UUID().uuidString).txt", veri)
            XCTAssertThrowsError(try DisBelge(url: url) { _, _ in }) { hata in
                XCTAssertEqual(hata as? DisDosyaHatasi, beklenen)
            }
        }
    }

    // MARK: BicimliEsleme

    private func qEkle(_ metin: String, _ aranan: String) -> String? {
        let ns = metin as NSString
        let aralik = ns.range(of: aranan)
        guard aralik.location != NSNotFound, aralik.length >= 2 else { return nil }
        let konum = aralik.location + aralik.length / 2
        let indeks = String.Index(utf16Offset: konum, in: metin)
        return String(metin[..<indeks]) + "Q" + String(metin[indeks...])
    }

    private func qluBelge(_ belge: NSAttributedString, _ aranan: String) -> NSAttributedString? {
        let ns = belge.string as NSString
        let aralik = ns.range(of: aranan)
        guard aralik.location != NSNotFound, aralik.length >= 2 else { return nil }
        let konum = aralik.location + aralik.length / 2
        let kopya = NSMutableAttributedString(attributedString: belge)
        let oznitelikler = kopya.attributes(at: aralik.location, effectiveRange: nil)
        let ek = NSAttributedString(string: "Q", attributes: oznitelikler)
        kopya.replaceCharacters(in: NSRange(location: konum, length: 0), with: ek)
        return kopya
    }

    private func bicimliOrnegiDene(_ ad: String, _ markdown: String, _ aranan: String,
                                   dosya: StaticString = #filePath, satir: UInt = #line) {
        let esleme = BicimliEsleme(asil: markdown, klasor: kok)
        let ayni = esleme.kaydedilecek(esleme.belge, ustbilgi: esleme.ustbilgi)
        XCTAssertTrue(baytAyni(ayni, markdown),
                      "\(ad): değişmemiş belge asıl ile aynı olmalı: \(ayni.debugDescription)",
                      file: dosya, line: satir)
        guard let yeniBelge = qluBelge(esleme.belge, aranan) else {
            XCTFail("\(ad): belgede '\(aranan)' bulunamadı: \(esleme.belge.string.debugDescription)",
                    file: dosya, line: satir)
            return
        }
        guard let beklenen = qEkle(markdown, aranan) else {
            XCTFail("\(ad): markdown'da '\(aranan)' bulunamadı", file: dosya, line: satir)
            return
        }
        XCTAssertNotNil(yeniBelge.attribute(kMarkdownKaynakAnahtari, at: 0, effectiveRange: nil),
                        "\(ad): kaynak anahtarı korunmalı", file: dosya, line: satir)
        let sonuc = esleme.kaydedilecek(yeniBelge, ustbilgi: esleme.ustbilgi)
        XCTAssertTrue(baytAyni(sonuc, beklenen),
                      "\(ad) [\(esleme.sonYol)]: beklenen \(beklenen.debugDescription), gelen \(sonuc.debugDescription)",
                      file: dosya, line: satir)
    }

    func testBicimliEslemeMarkdownOrnekleri() {
        let ornekler: [(String, String, String)] = [
            ("düz satır", "kelime\n", "kelime"),
            ("sonda satır sonu yok", "kelime", "kelime"),
            ("yıldız liste", "* kelime\n", "kelime"),
            ("artı liste", "+ kelime\n", "kelime"),
            ("tire liste", "- kelime\n", "kelime"),
            ("parantezli numara", "1) kelime\n", "kelime"),
            ("noktalı numara", "1. kelime\n", "kelime"),
            ("alt çizgi kalın", "__kalın__ kelime\n", "kelime"),
            ("yıldız eğik", "*eğik* kelime\n", "kelime"),
            ("setext başlık", "Başlık\n======\nkelime\n", "kelime"),
            ("yıldız ayırıcı", "kelime\n\n***\n\nson\n", "kelime"),
            ("tire ayırıcı", "kelime\n\n---\n\nson\n", "kelime"),
            ("girintili kod", "    kod kelime\n", "kelime"),
            ("tilde çit", "~~~\nkelime\n~~~\n", "kelime"),
            ("backtick çit", "```\nkelime\n```\n", "kelime"),
            ("borulu tablo", "| başlık |\n|---|---|\n| kelime |\n", "kelime"),
            ("borusuz tablo", "a | b\n--- | ---\nkelime | değer\n", "kelime"),
            ("bol sütunlu tablo", "| a | b |\n|---|---|\n| bir | kelime |\n", "kelime"),
            ("referans bağlantı", "[kelime][ref]\n\n[ref]: https://example.com\n", "kelime"),
            ("html yorumu", "<!-- kelime -->\n\nmetin\n", "kelime"),
            ("yaml front matter", "---\ntags: [a]\n---\n\nkelime\n", "kelime"),
            ("yıldızlı görev kutusu", "* [ ] kelime\n", "kelime"),
            ("tireli görev kutusu", "- [ ] kelime\n", "kelime"),
            ("iki boşluklu satır sonu", "satır  \nkelime\n", "kelime"),
            ("ters bölü kaçışları", "\\*kelime\\* ve \\_metin\\_\n", "kelime"),
            ("alıntı içinde liste", "> * kelime\n", "kelime"),
            ("boşluksuz başlık", "#Başlık\nkelime\n", "kelime"),
            ("çoklu boş satır", "kelime\n\n\n\nson\n", "kelime"),
            ("başlık kelimesi", "# Başlık\nmetin\n", "Başlık"),
            ("kalın ve eğik", "önce **kalın** *eğik* kelime\n", "kelime"),
            ("satır içi kod", "`kod` kelime\n", "kelime"),
            ("satır içi bağlantı", "[kelime](https://ornek.com)\n", "kelime"),
            ("wiki bağlantısı", "[[kelime]]\n", "kelime"),
            ("üstü çizili ve vurgu", "~~kelime~~ ve ==vurgu==\n", "kelime"),
            ("uyarı kutusu", "> [!💡 sarı] kelime\n", "kelime"),
            ("girintili numaralı liste", "  1. kelime\n", "kelime"),
            ("ikinci seviye madde", "  - kelime\n", "kelime")
        ]
        XCTAssertGreaterThanOrEqual(ornekler.count, 25)
        for (ad, markdown, aranan) in ornekler {
            bicimliOrnegiDene(ad, markdown, aranan)
        }
    }

    func testBicimliEslemeUzunBelgedeDegisiklikYalnizHarfiDegistirir() {
        let markdown = (0..<40).map { "satır \($0) kelime\n" }.joined()
        bicimliOrnegiDene("uzun belge", markdown, "kelime")
    }
}

private extension DisBelge {
    func kodlaSatiriTestIcin(asil: String, yeni: String, kodlama: DisMetin.Kodlama) -> Data {
        DisMetin(kodlama: kodlama, ham: satirSonlariniKoru(asil: asil, yeni: yeni)).kodla(
            satirSonlariniKoru(asil: asil, yeni: yeni))
    }
}
