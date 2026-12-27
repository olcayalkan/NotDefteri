import XCTest
@testable import NotDefteriCekirdek

final class SonSatirTiklamaTestleri: XCTestCase {
    private func belge(_ metin: String, _ oznitelikler: [NSAttributedString.Key: Any] = [:]) -> NSAttributedString {
        NSAttributedString(string: metin, attributes: oznitelikler)
    }

    func testBosBelgedeHedefSifir() {
        XCTAssertEqual(sonSatirAltinaTiklamaHedefi(belge("")), 0)
    }

    func testHedefSonGorunurSatirinSonudur() {
        XCTAssertEqual(sonSatirAltinaTiklamaHedefi(belge("abc")), 3)
        XCTAssertEqual(sonSatirAltinaTiklamaHedefi(belge("abc\n")), 4)
        // Sondaki boş satırlar yazının altında kalmalı.
        XCTAssertEqual(sonSatirAltinaTiklamaHedefi(belge("abc\n\n\n")), 4)
        XCTAssertEqual(sonSatirAltinaTiklamaHedefi(belge("abc\n  \n")), 4)
    }

    /// Boş uyarı/madde satırının başına konmak yazıyı bloğun üstüne çıkarır; hedef son olmalı.
    func testSondakiBosYapisalSatirdaHedefBelgeninSonudur() {
        let uyari = belge("abc\n", [kUyariKutusuAnahtari: ["kimlik": "x"]])
        XCTAssertEqual(sonSatirAltinaTiklamaHedefi(uyari), uyari.length)
        let madde = belge("abc\n", [kMetinBloguAnahtari: ["tur": "madde"]])
        XCTAssertEqual(sonSatirAltinaTiklamaHedefi(madde), madde.length)
    }

    func testKutuAltindaBosSatirVarsaKonumuBulur() {
        let kod = NSMutableAttributedString(string: "abc\ndef\n", attributes: [kKodBloguAnahtari: ["kimlik": "x"]])
        kod.append(belge("\n"))
        // Kutunun hemen altındaki satır sonu boş düz satırdır.
        XCTAssertEqual(kutuAltindakiBosSatirKonumu(kod, konum: 0), kod.length - 1)
    }

    func testKutuAltindaBosSatirYoksaNil() {
        XCTAssertNil(kutuAltindakiBosSatirKonumu(belge("abc\n"), konum: 0))
        let dolu = belge("abc\nalt\n", [kKodBloguAnahtari: ["kimlik": "x"]])
        // Kod yalnızca ilk satırı kapsıyor; altındaki satır dolu.
        XCTAssertNil(kutuAltindakiBosSatirKonumu(dolu, konum: 0))
    }
}
