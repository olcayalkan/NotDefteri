import XCTest
@testable import NotDefteriCekirdek

/// `agacYapisi` sırasız/tarihsizdir; `agacOlayi` izleyici yolunu tek kararla sınıflar.
final class AgacIzlemeTestleri: GeciciKokTestCase {

    private func dugumKur(_ yol: String, icerik: Bool = true, sabit: Bool = false,
                          cocuklar: [AgacDugumu] = []) -> AgacDugumu {
        let klasor = kok.appendingPathComponent(yol, isDirectory: true)
        let dugum = AgacDugumu(icerikURL: icerik ? klasor.appendingPathComponent(kIcerikDosyaAdi) : nil,
                               klasorURL: klasor, cocuklar: cocuklar)
        dugum.sabit = sabit
        return dugum
    }

    // MARK: agacYapisi

    func testSiraDegisinceAyni() {
        let a = dugumKur("A", cocuklar: [dugumKur("A/B")])
        let b = dugumKur("B")
        XCTAssertEqual(agacYapisi([a, b]), agacYapisi([b, dugumKur("A", cocuklar: [dugumKur("A/B")])]))
    }

    func testTarihVeSiraDegisinceAyni() throws {
        let a = try sayfaKur("A")
        _ = try sayfaKur("B")
        let once = agacYapisi(agaciYukle(kok))
        // İçerik yeniden yazılınca tarih sıralaması değişir; yapı aynı kalmalıdır.
        try "# yeni\n".write(to: a, atomically: true, encoding: .utf8)
        XCTAssertEqual(agacYapisi(agaciYukle(kok)), once)
    }

    func testEklemeFarklidir() {
        XCTAssertNotEqual(agacYapisi([dugumKur("A")]), agacYapisi([dugumKur("A"), dugumKur("B")]))
        XCTAssertNotEqual(agacYapisi([dugumKur("A")]),
                          agacYapisi([dugumKur("A", cocuklar: [dugumKur("A/B")])]))
    }

    func testSilmeFarklidir() throws {
        _ = try sayfaKur("A")
        let once = agacYapisi(agaciYukle(kok))
        try fm.removeItem(at: kok.appendingPathComponent("A", isDirectory: true))
        XCTAssertNotEqual(agacYapisi(agaciYukle(kok)), once)
    }

    func testAdDegisimiFarklidir() {
        XCTAssertNotEqual(agacYapisi([dugumKur("Eski")]), agacYapisi([dugumKur("Yeni")]))
    }

    func testTasimaFarklidir() {
        XCTAssertNotEqual(agacYapisi([dugumKur("A")]), agacYapisi([dugumKur("Ust/A")]))
    }

    func testSabitlemeFarklidir() {
        XCTAssertNotEqual(agacYapisi([dugumKur("A")]), agacYapisi([dugumKur("A", sabit: true)]))
    }

    func testKapsayiciIleSayfaFarklidir() {
        XCTAssertNotEqual(agacYapisi([dugumKur("A")]), agacYapisi([dugumKur("A", icerik: false)]))
    }

    func testNFCNFDFarkiFarklidir() {
        let nfc = "Café"
        let nfd = "Cafe\u{0301}"
        // String karşılaştırması kanonik eşdeğerliği gizler; baytlar farklıdır.
        XCTAssertEqual(nfc, nfd)
        #if os(Linux)
        // Linux'ta iki yazılış iki ayrı dosyadır; ad değişimi yapı değişimi sayılmalı.
        XCTAssertNotEqual(agacYapisi([dugumKur(nfc)]), agacYapisi([dugumKur(nfd)]))
        #else
        // macOS'ta URL yolu dosya sistemi biçimine (NFD) çevirir; APFS ikisini aynı dosya sayar.
        XCTAssertEqual(agacYapisi([dugumKur(nfc)]), agacYapisi([dugumKur(nfd)]))
        #endif
    }

    // MARK: agacOlayi

    func testGizliYollarYoktur() {
        let bos: Set<String> = []
        XCTAssertEqual(agacOlayi(kok.appendingPathComponent(".gecmis"), bilinenNotlar: bos, bilinenKlasorler: bos), .yok)
        XCTAssertEqual(agacOlayi(kok.appendingPathComponent("A/.sira.json"), bilinenNotlar: bos, bilinenKlasorler: bos), .yok)
        XCTAssertEqual(agacOlayi(kok.appendingPathComponent("A/.gecici.tmp"), bilinenNotlar: bos, bilinenKlasorler: bos), .yok)
    }

    func testEklerVeGorsellerYoktur() throws {
        let bos: Set<String> = []
        try fm.createDirectory(at: kok.appendingPathComponent("A/ekler", isDirectory: true), withIntermediateDirectories: true)
        try fm.createDirectory(at: kok.appendingPathComponent("A/\(kGorsellerKlasorAdi)", isDirectory: true), withIntermediateDirectories: true)
        XCTAssertEqual(agacOlayi(kok.appendingPathComponent("A/ekler"), bilinenNotlar: bos, bilinenKlasorler: bos), .yok)
        XCTAssertEqual(agacOlayi(kok.appendingPathComponent("A/\(kGorsellerKlasorAdi)"), bilinenNotlar: bos, bilinenKlasorler: bos), .yok)
    }

    func testBilinenNotVarkenIceriktir() throws {
        let not = try sayfaKur("Bilinen")
        XCTAssertEqual(agacOlayi(not, bilinenNotlar: [not.path], bilinenKlasorler: [sayfaKlasoru(not).path]), .icerik)
    }

    func testBilinenNotYoksaYapidir() throws {
        let not = try sayfaKur("Bilinen")
        try fm.removeItem(at: not)
        XCTAssertEqual(agacOlayi(not, bilinenNotlar: [not.path], bilinenKlasorler: [sayfaKlasoru(not).path]), .yapi)
    }

    func testBilinenKlasorHerZamanYapidir() throws {
        let varKlasor = kok.appendingPathComponent("Var", isDirectory: true)
        try fm.createDirectory(at: varKlasor, withIntermediateDirectories: true)
        let yokKlasor = kok.appendingPathComponent("Yok", isDirectory: true)
        let bilinen: Set<String> = [varKlasor.path, yokKlasor.path]
        XCTAssertEqual(agacOlayi(varKlasor, bilinenNotlar: [], bilinenKlasorler: bilinen), .yapi)
        XCTAssertEqual(agacOlayi(yokKlasor, bilinenNotlar: [], bilinenKlasorler: bilinen), .yapi)
    }

    func testBilinmeyenKlasorVeyaMdYapidir() throws {
        _ = try duzNotKur("Duz")
        try fm.createDirectory(at: kok.appendingPathComponent("YeniKlasor", isDirectory: true), withIntermediateDirectories: true)
        try "# buyuk\n".write(to: kok.appendingPathComponent("Buyuk.MD"), atomically: true, encoding: .utf8)
        XCTAssertEqual(agacOlayi(kok.appendingPathComponent("YeniKlasor"), bilinenNotlar: [], bilinenKlasorler: []), .yapi)
        XCTAssertEqual(agacOlayi(kok.appendingPathComponent("Duz.md"), bilinenNotlar: [], bilinenKlasorler: []), .yapi)
        XCTAssertEqual(agacOlayi(kok.appendingPathComponent("Buyuk.MD"), bilinenNotlar: [], bilinenKlasorler: []), .yapi)
    }

    func testBilinmeyenDigerleriYoktur() throws {
        try "metin\n".write(to: kok.appendingPathComponent("dosya.txt"), atomically: true, encoding: .utf8)
        XCTAssertEqual(agacOlayi(kok.appendingPathComponent("dosya.txt"), bilinenNotlar: [], bilinenKlasorler: []), .yok)
        XCTAssertEqual(agacOlayi(kok.appendingPathComponent("Yok.md"), bilinenNotlar: [], bilinenKlasorler: []), .yok)
        XCTAssertEqual(agacOlayi(kok.appendingPathComponent("YokKlasor"), bilinenNotlar: [], bilinenKlasorler: []), .yok)
    }
}
