import XCTest
@testable import NotDefteriCekirdek

/// Enter ve geri silme: liste/görev/alıntı devam eder, boş satırda yapıdan çıkılır.
/// İki platform da bu kuralı kullanır; sonuç kaydedilen Markdown üzerinden ölçülür.
final class YapiEnterTestleri: XCTestCase {

    /// İmleç verilmezse belgenin sonundadır.
    private func enter(_ md: String, imlec: Int? = nil) -> String? {
        let belge = NSMutableAttributedString(attributedString: markdowndenAttributedStringUret(md))
        guard let degisim = yapiEnterKurali(belge, imlec: NSRange(location: imlec ?? belge.length, length: 0)) else { return nil }
        belge.replaceCharacters(in: degisim.aralik, with: degisim.metin)
        return markdownMetniUret(belge)
    }

    private func geriSil(_ md: String) -> String? {
        let belge = NSMutableAttributedString(attributedString: markdowndenAttributedStringUret(md))
        // İmleç son satırın işaretinden hemen sonra.
        let son = (belge.string as NSString).paragraphRange(for: NSRange(location: belge.length, length: 0))
        let imlec = son.location + blokIsaretiUzunlugu(belge, konum: son.location)
        guard let degisim = yapiDevamindaGeriSil(belge, imlec: NSRange(location: imlec, length: 0)) else { return nil }
        belge.replaceCharacters(in: degisim.aralik, with: degisim.metin)
        return markdownMetniUret(belge)
    }

    func testMaddeListesiDevamEder() {
        XCTAssertEqual(enter("- bir"), "- bir\n- ")
    }

    func testNumaraliListeArtar() {
        XCTAssertEqual(enter("1. bir"), "1. bir\n2. ")
    }

    func testGorevYeniAcikGorevAcar() {
        XCTAssertEqual(enter("- [x] bitti"), "- [x] bitti\n- [ ] ")
    }

    func testAlintiDevamEder() {
        XCTAssertEqual(enter("> söz"), "> söz\n> ")
    }

    /// Boş maddede Enter listeden çıkar; imleç yeni, boş ve normal bir paragrafa geçer.
    func testBosMaddedeListedenCikilir() throws {
        let iki = try XCTUnwrap(enter("- bir"))
        XCTAssertEqual(enter(iki), "- bir\n\n")
    }

    func testDuzParagraftaKuralDevredisi() {
        XCTAssertNil(enter("düz metin"), "normal paragrafta sistemin Enter'ı çalışmalı")
    }

    func testBaslikSonrasiNormalParagraf() throws {
        let sonuc = try XCTUnwrap(enter("# Başlık"))
        XCTAssertEqual(sonuc, "# Başlık\n")
    }

    func testOrtadanBolunenMaddeIkiMaddeOlur() throws {
        let belge = markdowndenAttributedStringUret("- birinci")
        let ortasi = (belge.string as NSString).range(of: "inci").location
        XCTAssertEqual(enter("- birinci", imlec: ortasi), "- bir\n- inci")
    }

    func testGeriSilmeDevamSatiriniBirlestirir() {
        XCTAssertEqual(geriSil("- bir\n- iki"), "- biriki")
    }

    func testFarkliTurlerBirlesmez() {
        XCTAssertNil(geriSil("- bir\n1. iki"))
    }

    /// Üç maddeli numaralı listenin üstünde/altında düz paragraf varken ilk maddenin sonunda
    /// Enter: alttaki maddelerin numarası bir artar, düz paragraflar aynen kalır.
    func testNumaraliListeDuzParagrafArasindaIlkMaddedeEnterAltNumaralariArtirir() {
        let belge = markdowndenAttributedStringUret("düz\n\n1. bir\n2. iki\n3. üç\n\nalt")
        let bir = (belge.string as NSString).range(of: "bir").upperBound
        XCTAssertEqual(enter("düz\n\n1. bir\n2. iki\n3. üç\n\nalt", imlec: bir),
                       "düz\n\n1. bir\n2. \n3. iki\n4. üç\n\nalt")
    }

    /// Aynı belgede ikinci maddenin ortasında Enter: madde bölünür, sonrası yeniden
    /// numaralanır, alttaki paragraf bozulmaz.
    func testNumaraliListeDuzParagrafArasindaIkinciMaddeninOrtasindaEnterBoler() {
        let belge = markdowndenAttributedStringUret("düz\n\n1. bir\n2. iki\n3. üç\n\nalt")
        let i = (belge.string as NSString).range(of: "iki").location + 1
        XCTAssertEqual(enter("düz\n\n1. bir\n2. iki\n3. üç\n\nalt", imlec: i),
                       "düz\n\n1. bir\n2. i\n3. ki\n4. üç\n\nalt")
    }

    /// Üstünde/altında düz paragraf olan iki satırlı alıntının ilk satırının ortasında
    /// Enter: iki alıntı satırı oluşur, alıntı devamı ve alttaki paragraf bozulmaz.
    func testAlintiDuzParagrafArasindaOrtadanEnterIkiAlintiSatiriOlur() {
        let belge = markdowndenAttributedStringUret("düz\n\n> söz\n> devam\n\nalt")
        let s = (belge.string as NSString).range(of: "söz").location + 1
        XCTAssertEqual(enter("düz\n\n> söz\n> devam\n\nalt", imlec: s),
                       "düz\n\n> s\n> öz\n> devam\n\nalt")
    }

    /// Başlığın ortasında Enter: ikinci parça düz metin olur.
    func testBasliginOrtasindaEnterIkinciParcaDuzMetinOlur() {
        let belge = markdowndenAttributedStringUret("# Başlık metni")
        let metni = (belge.string as NSString).range(of: "metni").location
        XCTAssertEqual(enter("# Başlık metni", imlec: metni), "# Başlık \nmetni")
    }

    /// Kalın yazılmış maddenin sonunda Enter: kuralın döndürdüğü yazımda kalın özelliği korunur.
    func testKalinMaddeninSonundaEnterYazimdaKalinKalir() throws {
        let belge = NSMutableAttributedString(attributedString: markdowndenAttributedStringUret("- **kalın**"))
        let imlec = (belge.string as NSString).range(of: "kalın").upperBound
        let degisim = try XCTUnwrap(yapiEnterKurali(belge, imlec: NSRange(location: imlec, length: 0)))
        XCTAssertEqual(degisim.yazim[kKalinAnahtari] as? Bool, true)
    }

    /// Üstünde düz paragraf olan iki satırlı alıntının ikinci satırında geri silme:
    /// satırlar birleşir, üstteki paragraf aynen kalır.
    func testAlintiDuzParagrafAltindaIkinciSatirdaGeriSilBirlestirir() {
        XCTAssertEqual(geriSil("düz\n\n> bir\n> iki"), "düz\n\n> biriki")
    }

    /// İki satırlı kod bloğunun ikinci satırında geri silme: kuralın döndürdüğü yazımda
    /// kod bloğu sınırı korunur.
    func testKodBloguIkinciSatirdaGeriSilYazimdaKodBloguKalir() throws {
        let belge = NSMutableAttributedString(attributedString: markdowndenAttributedStringUret("```swift\nilk\nson\n```\n"))
        let imlec = (belge.string as NSString).range(of: "son").location
        let degisim = try XCTUnwrap(yapiDevamindaGeriSil(belge, imlec: NSRange(location: imlec, length: 0)))
        XCTAssertNotNil(degisim.yazim[kKodBloguAnahtari])
    }

    /// Alıntı içinde seçili metin varken Enter: yalnız seçili metin silinir, alıntı
    /// devamı ve alttaki paragraf bozulmaz.
    func testAlintiSecimUzerindeEnterYalnizSecimiSiler() throws {
        let belge = NSMutableAttributedString(attributedString: markdowndenAttributedStringUret("düz\n\n> söz\n> devam\n\nalt"))
        let soz = (belge.string as NSString).range(of: "söz")
        let degisim = try XCTUnwrap(yapiEnterKurali(belge, imlec: soz))
        belge.replaceCharacters(in: degisim.aralik, with: degisim.metin)
        XCTAssertEqual(markdownMetniUret(belge), "düz\n\n> \n> \n> devam\n\nalt")
    }
}
