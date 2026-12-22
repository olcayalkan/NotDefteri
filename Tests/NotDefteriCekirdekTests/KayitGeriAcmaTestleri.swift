import XCTest
@testable import NotDefteriCekirdek

/// Kaydedilen notun geri açılınca aynı kalması.
final class KayitGeriAcmaTestleri: XCTestCase {
    private func ac(_ md: String) -> NSAttributedString { markdowndenAttributedStringUret(md) }
    /// Kaydeder. Değişmeyen paragraf özgün metninden aynen yazıldığı için o kaynak silinir; yoksa kaydetme kodu hiç sınanmaz.
    private func kaydet(_ m: NSAttributedString) -> String {
        let k = NSMutableAttributedString(attributedString: m)
        k.removeAttribute(kMarkdownKaynakAnahtari, range: NSRange(location: 0, length: k.length))
        return markdownMetniUret(k)
    }
    /// `parca` metninin ilk karakterindeki öznitelik.
    private func deger(_ m: NSAttributedString, _ parca: String, _ anahtar: NSAttributedString.Key) -> Any? {
        let yer = (m.string as NSString).range(of: parca)
        guard yer.location != NSNotFound else { XCTFail("\(parca) bulunamadı: \(m.string)"); return nil }
        return m.attribute(anahtar, at: yer.location, effectiveRange: nil)
    }

    // 1. Başlık ve altındaki düz satır.
    func testBaslikVeAltindakiDuzSatir() {
        let girdi = "# Başlık\ndüz"
        let m = ac(girdi)
        XCTAssertEqual(deger(m, "Başlık", kBaslikSeviyesiAnahtari) as? Int, 1)
        XCTAssertNil(deger(m, "düz", kBaslikSeviyesiAnahtari))
        XCTAssertEqual(kaydet(m), girdi)
    }

    // 2. Satır içi kod.
    func testSatirIciKodGirdileriGeriAcilincaAyniKalsin() {
        let durumlar: [(girdi: String, icerik: String)] = [
            ("`` `a ``", "`a"),
            ("`` a` ``", "a`"),
            ("``a`b``", "a`b"),
            ("`  a  `", " a "),
        ]
        for d in durumlar {
            let m = ac(d.girdi)
            XCTAssertEqual(m.string, d.icerik, "girdi: \(d.girdi)")
            XCTAssertEqual(deger(m, d.icerik, kSatirIciKodAnahtari) as? Bool, true, "girdi: \(d.girdi)")
            XCTAssertEqual(kaydet(m), d.girdi, "girdi: \(d.girdi)")
        }
    }

    // 3. Kaçışlı yıldızlar italik sayılmaz.
    func testKacisliYildizlarItalikOlmasin() {
        let girdi = "\\*a\\*"
        let m = ac(girdi)
        XCTAssertEqual(m.string, "*a*")
        XCTAssertNil(deger(m, "a", kItalikAnahtari))
        XCTAssertEqual(kaydet(m), girdi)
    }

    // 4. Sonu tek ters bölüyle biten metin.
    func testSonuTekTersBoluyleBitenMetinAyniKalsin() {
        let girdi = "son\\"
        let m = ac(girdi)
        XCTAssertEqual(m.string, girdi)
        XCTAssertEqual(ac(kaydet(m)).string, girdi)
    }

    // 5. Kaçışlı köşeli parantez sayfa bağına dönüşmesin.
    func testKacisliKoseParantezSayfaBaginaDonusmesin() {
        let m = ac("\\[[Sayfa]]")
        XCTAssertEqual(m.string, "[[Sayfa]]")
        XCTAssertNil(deger(m, "Sayfa", kSayfaBagiAnahtari))
        XCTAssertEqual(deger(m, "[", kKacisliKoseParantezAnahtari) as? Bool, true)
        let geri = ac(kaydet(m))
        XCTAssertNil(deger(geri, "Sayfa", kSayfaBagiAnahtari))
    }

    // 6. Sayfa bağı içinde yıldızlar biçim olarak kalsın.
    func testSayfaBagiIcindekiYildizlarGeriAcilincaAyniKalsin() {
        let girdi = "bak [[A *b* c]] son"
        let m = ac(girdi)
        XCTAssertEqual(deger(m, "b*", kSayfaBagiAnahtari) as? String, "A *b* c")
        XCTAssertEqual(kaydet(m), girdi)
    }

    // 7. Alıntı içindeki bağlantı ve alıntı özelliği.
    func testAlintiIcindekiBaglantiGeriAcilincaAyniKalsin() {
        let girdi = "> [ad](https://example.com) son"
        let m = ac(girdi)
        XCTAssertEqual(deger(m, "ad", kBaglantiAnahtari) as? URL, URL(string: "https://example.com"))
        XCTAssertNotNil(deger(m, "ad", kMetinBloguAnahtari))
        XCTAssertEqual(kaydet(m), girdi)
    }

    // 8. Öznitelikle kurulup kaydedilen bağlantı.
    func testOznitelikliBaglantiKaydedilipGeriAcilincaAyniKalsin() {
        let m = NSAttributedString(string: "a[b]c", attributes: [kBaglantiAnahtari: URL(string: "https://example.com")!])
        let geri = ac(kaydet(m))
        XCTAssertEqual(geri.string, "a[b]c")
        XCTAssertEqual(deger(geri, "b", kBaglantiAnahtari) as? URL, URL(string: "https://example.com"))
    }

    // 9. Düz yazılan işaretler biçime dönüşmesin.
    func testDuzYazilanIsaretlerBicimOlmasin() {
        let durumlar = ["==a==", "~~a~~", "**a**", "1. madde", "- madde", "# a", "> a", "`a`", "![a](b.png)", "[a](https://example.com)"]
        for s in durumlar {
            let m = NSAttributedString(string: s)
            let geri = ac(kaydet(m))
            XCTAssertEqual(geri.string, s, "girdi: \(s)")
            let orta = s.count / 2
            XCTAssertNil(geri.attribute(kVurguAnahtari, at: orta, effectiveRange: nil), s)
            XCTAssertNil(geri.attribute(kUstuCiziliAnahtari, at: orta, effectiveRange: nil), s)
            XCTAssertNil(geri.attribute(kKalinAnahtari, at: orta, effectiveRange: nil), s)
            XCTAssertNil(geri.attribute(kSatirIciKodAnahtari, at: orta, effectiveRange: nil), s)
            XCTAssertNil(geri.attribute(kMetinBloguAnahtari, at: orta, effectiveRange: nil), s)
            XCTAssertNil(geri.attribute(kBaslikSeviyesiAnahtari, at: orta, effectiveRange: nil), s)
        }
    }

    // 10. Metin içindeki düz URL bağlantı olsun, etrafında olan olmasın.
    func testDuzYazilanUrlBaglantiOlupEtrafOlmasin() {
        let girdi = "önce https://example.com/a*b sonra"
        let m = ac(girdi)
        XCTAssertEqual(m.string, girdi)
        XCTAssertEqual(deger(m, "https", kBaglantiAnahtari) as? URL, URL(string: "https://example.com/a*b"))
        XCTAssertNil(deger(m, "sonra", kBaglantiAnahtari))
        XCTAssertEqual(kaydet(m), girdi)
    }

    // 11. Öznitelikle kurulup kaydedilen vurgu.
    func testOznitelikliVurguKaydedilipGeriAcilincaAyniKalsin() {
        let m = NSAttributedString(string: "a==b", attributes: [kVurguAnahtari: true])
        let geri = ac(kaydet(m))
        XCTAssertEqual(geri.string, "a==b")
        XCTAssertEqual(deger(geri, "b", kVurguAnahtari) as? Bool, true)
    }

    // 12. Kapanmamış ters tırnakla biten metin.
    func testKapanmamisTersTirnakAyniKalsin() {
        let girdi = "son `"
        let m = ac(girdi)
        XCTAssertEqual(m.string, girdi)
        XCTAssertEqual(ac(kaydet(m)).string, girdi)
    }

    // 13. Boş başlık satırı.
    func testBosBaslikSatiriGeriAcilincaAyniKalsin() {
        let girdi = "# \ndüz"
        let m = ac(girdi)
        XCTAssertEqual(kaydet(m), girdi)
    }

}
