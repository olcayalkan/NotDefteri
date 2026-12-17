import XCTest
@testable import NotDefteriCekirdek

/// `NotKaydedici` testleri. Pencere kurmadan çalışır — kayıt mantığının
/// arayüzden ayrılmasının asıl kazancı bu.
final class KaydediciTestleri: XCTestCase {

    private var klasor: URL!

    override func setUpWithError() throws {
        klasor = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("kaydedici-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: klasor, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: klasor)
    }

    private func url(_ ad: String = "not.md") -> URL {
        klasor.appendingPathComponent(ad)
    }

    /// Üst klasörün yerinde sıradan bir dosya durur; klasör oluşturulamaz.
    /// `/System` gibi korumalı yollar Linux'ta root için yazılabilir, bu her yerde başarısız olur.
    private func yazilamazURL() throws -> URL {
        let engel = url("engel")
        try Data().write(to: engel)
        return engel.appendingPathComponent("not.md")
    }

    // MARK: Yazma

    func testYazmaDiskeIsler() throws {
        let k = NotKaydedici()
        let hedef = url()

        XCTAssertEqual(k.yaz(metin: "merhaba", url: hedef, mevcutURL: nil), .yazildi)
        XCTAssertEqual(try String(contentsOf: hedef, encoding: .utf8), "merhaba")
        XCTAssertFalse(k.duzenlendiMi, "başarılı yazımdan sonra temiz olmalı")
    }

    func testEksikKlasorOlusturulur() throws {
        let k = NotKaydedici()
        let hedef = klasor.appendingPathComponent("yeni/alt/not.md")

        XCTAssertEqual(k.yaz(metin: "x", url: hedef, mevcutURL: nil), .yazildi)
        XCTAssertTrue(FileManager.default.fileExists(atPath: hedef.path))
    }

    func testAyniIcerikTekrarYazilmaz() {
        let k = NotKaydedici()
        let hedef = url()

        XCTAssertEqual(k.yaz(metin: "ayni", url: hedef, mevcutURL: nil), .yazildi)
        XCTAssertEqual(k.yaz(metin: "ayni", url: hedef, mevcutURL: hedef), .gerekmedi)
    }

    func testDegisenIcerikYenidenYazilir() {
        let k = NotKaydedici()
        let hedef = url()

        XCTAssertEqual(k.yaz(metin: "bir", url: hedef, mevcutURL: nil), .yazildi)
        XCTAssertEqual(k.yaz(metin: "iki", url: hedef, mevcutURL: hedef), .yazildi)
    }

    /// Dosya diskten silinmişse aynı içerik olsa da yeniden yazılmalı.
    func testDosyaSilinmisseYenidenYazilir() throws {
        let k = NotKaydedici()
        let hedef = url()

        XCTAssertEqual(k.yaz(metin: "ayni", url: hedef, mevcutURL: nil), .yazildi)
        try FileManager.default.removeItem(at: hedef)
        XCTAssertEqual(k.yaz(metin: "ayni", url: hedef, mevcutURL: hedef), .yazildi,
                       "dosya yoksa içerik aynı olsa da yazılmalı")
    }

    func testBaskaDosyayaAyniIcerikYazilir() {
        let k = NotKaydedici()
        XCTAssertEqual(k.yaz(metin: "ayni", url: url("a.md"), mevcutURL: nil), .yazildi)
        XCTAssertEqual(k.yaz(metin: "ayni", url: url("b.md"), mevcutURL: url("a.md")), .yazildi,
                       "hedef değiştiyse yazılmalı")
    }

    // MARK: Başarısızlık — bu bir hatanın regresyon testi

    /// Yazma başarısız olduğunda durum GÜNCELLENMEMELİ.
    /// Eskiden güncelleniyordu: not kaydedilmediği hâlde "kaydedildi" sayılıyor,
    /// sonraki otomatik kayıtlar "değişmemiş" deyip atlıyor, kullanıcı
    /// yazdığını sessizce kaybediyordu.
    func testBasarisizYazimDurumuBozmaz() throws {
        let k = NotKaydedici()
        let iyi = url()
        XCTAssertEqual(k.yaz(metin: "guvenli", url: iyi, mevcutURL: nil), .yazildi)

        k.degisiklikIsaretle()
        let yazilamaz = try yazilamazURL()
        guard case .basarisiz = k.yaz(metin: "kayip", url: yazilamaz, mevcutURL: iyi) else {
            return XCTFail("yazılamayan yola yazım başarısız olmalıydı")
        }

        XCTAssertEqual(k.sonYazilanIcerik, "guvenli", "son yazılan içerik korunmalı")
        XCTAssertTrue(k.duzenlendiMi, "kaydedilmemiş değişiklik işareti durmalı ki yeniden denensin")
    }

    /// Başarısızlıktan sonra tekrar denenince yazabilmeli.
    func testBasarisizliktanSonraYenidenDenenebilir() throws {
        let k = NotKaydedici()
        let yazilamaz = try yazilamazURL()
        guard case .basarisiz = k.yaz(metin: "icerik", url: yazilamaz, mevcutURL: nil) else {
            return XCTFail("başarısız olmalıydı")
        }
        XCTAssertEqual(k.yaz(metin: "icerik", url: url(), mevcutURL: nil), .yazildi)
    }

    // MARK: Durum yönetimi

    func testSifirlaDurumuTemizler() {
        let k = NotKaydedici()
        k.degisiklikIsaretle()
        XCTAssertTrue(k.duzenlendiMi)

        k.sifirla(sonYazilan: "acilan not")
        XCTAssertEqual(k.sonYazilanIcerik, "acilan not")
        XCTAssertFalse(k.duzenlendiMi)
        XCTAssertFalse(k.zamanlayiciKurulu, "sıfırlama bekleyen zamanlayıcıyı da iptal etmeli")
    }

    func testYazmakGerekliMantigi() {
        let k = NotKaydedici()
        let hedef = url()
        _ = k.yaz(metin: "ayni", url: hedef, mevcutURL: nil)

        XCTAssertFalse(k.yazmakGerekli(metin: "ayni", url: hedef, mevcutURL: hedef))
        XCTAssertTrue(k.yazmakGerekli(metin: "farkli", url: hedef, mevcutURL: hedef))
        XCTAssertTrue(k.yazmakGerekli(metin: "ayni", url: url("b.md"), mevcutURL: hedef))
    }

    // MARK: Zamanlayıcı

    func testZamanlayiciTekAtimlik() {
        let k = NotKaydedici(aralik: 60)
        k.zamanlayiciKur {}
        XCTAssertTrue(k.zamanlayiciKurulu)

        k.zamanlayiciKur {}   // ikinci çağrı yenisini açmamalı
        k.bekleyeniIptalEt()
        XCTAssertFalse(k.zamanlayiciKurulu)
    }

    func testZamanlayiciTetiklenir() {
        let k = NotKaydedici(aralik: 0.05)
        let beklenti = expectation(description: "otomatik kayıt tetiklendi")
        k.zamanlayiciKur { beklenti.fulfill() }
        wait(for: [beklenti], timeout: 2)
        XCTAssertFalse(k.zamanlayiciKurulu, "tetiklendikten sonra kendini bırakmalı")
    }

    func testBasariliYazimBekleyeniIptalEder() {
        let k = NotKaydedici(aralik: 60)
        k.zamanlayiciKur {}
        _ = k.yaz(metin: "x", url: url(), mevcutURL: nil)
        XCTAssertFalse(k.zamanlayiciKurulu)
    }

    // MARK: Dış değişiklik

    func testDiskDurumuDortHali() throws {
        let hedef = url()
        XCTAssertEqual(DiskDurumu.bak(hedef, sonBilinen: "abc"), .yok)
        try "abc".write(to: hedef, atomically: true, encoding: .utf8)
        XCTAssertEqual(DiskDurumu.bak(hedef, sonBilinen: "abc"), .ayni)
        try "xyz".write(to: hedef, atomically: true, encoding: .utf8)
        XCTAssertEqual(DiskDurumu.bak(hedef, sonBilinen: "abc"), .degisti("xyz"))
        try Data([0xFF, 0xFE]).write(to: hedef)
        guard case .okunamadi(let neden) = DiskDurumu.bak(hedef, sonBilinen: "abc"), !neden.isEmpty else {
            return XCTFail("UTF-8 olmayan dosya okunamadi olmalıydı")
        }
    }

    /// Bayt karşılaştırması NFC/NFD farkını da değişti sayar; String == gizlerdi.
    func testDiskDurumuNFCNFD() throws {
        let hedef = url()
        let nfd = "cafe\u{0301}"
        try nfd.write(to: hedef, atomically: true, encoding: .utf8)
        XCTAssertEqual(DiskDurumu.bak(hedef, sonBilinen: "caf\u{E9}"), .degisti(nfd))
    }

    func testDisDegisiklikEzilmezVeYedekleYazilir() throws {
        let k = NotKaydedici()
        let hedef = url()
        XCTAssertEqual(k.yaz(metin: "ilk", url: hedef, mevcutURL: nil), .yazildi)
        XCTAssertTrue(k.kendiYazdigiMi)
        k.sifirla(sonYazilan: "ilk")
        XCTAssertFalse(k.kendiYazdigiMi)
        k.degisiklikIsaretle()
        try "dis".write(to: hedef, atomically: true, encoding: .utf8)

        XCTAssertEqual(k.yaz(metin: "bizim", url: hedef, mevcutURL: hedef), .disaridaDegismis("dis"))
        XCTAssertEqual(k.sonYazilanIcerik, "ilk")
        XCTAssertTrue(k.duzenlendiMi)
        XCTAssertEqual(try oku(hedef), "dis")

        XCTAssertEqual(k.yaz(metin: "bizim", url: hedef, mevcutURL: hedef, yedeklenenDisSurum: "dis"), .yazildi)
        XCTAssertEqual(try oku(hedef), "bizim")
        XCTAssertTrue(k.kendiYazdigiMi)
        XCTAssertFalse(k.duzenlendiMi)
    }

    private func oku(_ url: URL) throws -> String { try String(contentsOf: url, encoding: .utf8) }

    func testUTF8OlmayanDosyaEzilmez() throws {
        let k = NotKaydedici()
        let hedef = url()
        _ = k.yaz(metin: "ilk", url: hedef, mevcutURL: nil)
        k.sifirla(sonYazilan: "ilk")
        k.degisiklikIsaretle()
        let bozuk = Data([0xFF, 0xFE, 0x41])
        try bozuk.write(to: hedef)

        guard case .basarisiz(let neden) = k.yaz(metin: "bizim", url: hedef, mevcutURL: hedef) else {
            return XCTFail("okunamayan dosya üzerine yazılmamalıydı")
        }
        XCTAssertTrue(neden.contains("okunamadığı için üzerine yazılmadı"), "neden: \(neden)")
        XCTAssertEqual(try Data(contentsOf: hedef), bozuk)
        XCTAssertTrue(k.duzenlendiMi)
        XCTAssertEqual(k.sonYazilanIcerik, "ilk")
    }

    func testDisMetinBizimkiyleAyniBaytsaGerekmedi() throws {
        let k = NotKaydedici()
        let hedef = url()
        _ = k.yaz(metin: "ilk", url: hedef, mevcutURL: nil)
        k.sifirla(sonYazilan: "ilk")
        k.degisiklikIsaretle()
        try "bizim".write(to: hedef, atomically: true, encoding: .utf8)

        XCTAssertEqual(k.yaz(metin: "bizim", url: hedef, mevcutURL: hedef), .gerekmedi)
        XCTAssertFalse(k.duzenlendiMi)
        XCTAssertEqual(k.sonYazilanIcerik, "bizim")
    }

    func testBagYaziminiBenimseEslesen() throws {
        let k = NotKaydedici()
        let hedef = url()
        let eski = "[[Eski]] ve metin"
        _ = k.yaz(metin: eski, url: hedef, mevcutURL: nil)
        k.sifirla(sonYazilan: eski)
        k.degisiklikIsaretle()
        try "[[Yeni]] ve metin".write(to: hedef, atomically: true, encoding: .utf8)

        k.bagYaziminiBenimse(["Eski": "Yeni"], url: hedef)
        XCTAssertEqual(k.sonYazilanIcerik, "[[Yeni]] ve metin")
        XCTAssertTrue(k.duzenlendiMi, "benimseme duzenlendiMi değerini değiştirmemeli")
    }

    func testBagYaziminiBenimseEslesmeyen() throws {
        let k = NotKaydedici()
        let hedef = url()
        let eski = "[[Eski]] ve metin"
        _ = k.yaz(metin: eski, url: hedef, mevcutURL: nil)
        k.sifirla(sonYazilan: eski)
        try "baska".write(to: hedef, atomically: true, encoding: .utf8)

        k.bagYaziminiBenimse(["Eski": "Yeni"], url: hedef)
        XCTAssertEqual(k.sonYazilanIcerik, eski)
    }
}
