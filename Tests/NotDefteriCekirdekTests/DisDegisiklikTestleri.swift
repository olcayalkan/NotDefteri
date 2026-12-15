import XCTest
@testable import NotDefteriCekirdek

/// `DisDegisikligiDenetle`: temizken yeniden yükleme, kendi sürümün yedeği ve diğer sonuçlar.
final class DisDegisiklikTestleri: GeciciKokTestCase {

    private func hazirla(_ metin: String = "ilk\n") throws -> (url: URL, kaydedici: NotKaydedici) {
        let url = try sayfaKur("Not", metin: metin)
        let kaydedici = NotKaydedici()
        kaydedici.sifirla(sonYazilan: metin)
        return (url, kaydedici)
    }

    private func denetle(_ url: URL, _ kaydedici: NotKaydedici,
                         yedekle: @escaping (String, URL) throws -> Void = { try SayfaGecmisi.hemenKaydet(metin: $0, icerikURL: $1) }) -> DisDegisikligiDenetle.Sonuc {
        DisDegisikligiDenetle(disSurumuYedekle: yedekle)(.init(url: url, kaydedici: kaydedici))
    }

    private func gecmisMetinleri(_ icerik: URL) throws -> [String] {
        let dizin = SayfaGecmisi.klasor(icerik)
        guard fm.fileExists(atPath: dizin.path) else { return [] }
        return try fm.contentsOfDirectory(atPath: dizin.path).sorted().map { ad in
            try oku(dizin.appendingPathComponent(ad))
        }
    }

    func testAyni() throws {
        let (url, k) = try hazirla()
        XCTAssertEqual(denetle(url, k), .ayni)
    }

    func testSonNilseAyni() throws {
        let url = try sayfaKur("Not", metin: "disk\n")
        let k = NotKaydedici()
        k.sifirla(sonYazilan: nil)
        XCTAssertEqual(denetle(url, k), .ayni)
    }

    func testTemizkenYenidenYukle() throws {
        let (url, k) = try hazirla()
        try "disaridan\n".write(to: url, atomically: true, encoding: .utf8)
        XCTAssertEqual(denetle(url, k), .yenidenYukle)
    }

    func testKendiYazdigiSurumGecmiseGirer() throws {
        let (url, k) = try hazirla()
        XCTAssertEqual(k.yaz(metin: "bizim\n", url: url, mevcutURL: url), .yazildi)
        XCTAssertTrue(k.kendiYazdigiMi)
        try "disaridan\n".write(to: url, atomically: true, encoding: .utf8)

        XCTAssertEqual(BagimlilikKonteyneri().disDegisikligiDenetle(.init(url: url, kaydedici: k)), .yenidenYukle)
        XCTAssertTrue(try gecmisMetinleri(url).contains("bizim\n"), "kendi sürümümüz geçmişte olmalı")
    }

    func testKaydedilmemisVar() throws {
        let (url, k) = try hazirla()
        k.degisiklikIsaretle()
        try "disaridan\n".write(to: url, atomically: true, encoding: .utf8)
        XCTAssertEqual(denetle(url, k), .kaydedilmemisVar)
        XCTAssertEqual(try oku(url), "disaridan\n")
        XCTAssertTrue(try gecmisMetinleri(url).isEmpty)
    }

    func testDosyaYok() throws {
        let (url, k) = try hazirla()
        try fm.removeItem(at: url)
        XCTAssertEqual(denetle(url, k), .dosyaYok)
    }

    func testOkunamadi() throws {
        let (url, k) = try hazirla()
        try Data([0xFF, 0xFE]).write(to: url)
        guard case .okunamadi(let neden) = denetle(url, k), !neden.isEmpty else {
            return XCTFail("okunamadı sonucu beklenirdi")
        }
    }

    func testYedeklenemedi() throws {
        let (url, k) = try hazirla()
        _ = k.yaz(metin: "bizim\n", url: url, mevcutURL: url)
        try "disaridan\n".write(to: url, atomically: true, encoding: .utf8)
        let sonuc = denetle(url, k) { _, _ in throw NSError(domain: "test", code: 1, userInfo: [NSLocalizedDescriptionKey: "yedek yok"]) }
        guard case .yedeklenemedi(let neden) = sonuc, neden.contains("yedek yok") else {
            return XCTFail("yedeklenemedi beklenirdi: \(sonuc)")
        }
        XCTAssertEqual(try oku(url), "disaridan\n")
    }
}
