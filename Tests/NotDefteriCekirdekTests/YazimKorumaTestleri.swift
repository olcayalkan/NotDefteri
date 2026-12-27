import XCTest
@testable import NotDefteriCekirdek

/// Dış dosya kaydedilirken düzenlenmeyen yerlerin özgün yazımı korunmalı.
final class YazimKorumaTestleri: XCTestCase {
    private func birlestir(_ taban: String, asil: String, yeni: String, _ i: BirlestirmeInceligi) -> String {
        ucYonluBirlestir(asil: asil, taban: taban, yeni: yeni, incelik: i)
    }
    private let ikisi: [BirlestirmeInceligi] = [.satir, .karakter]

    // 1. CRLF ve CR eşit sayıdaysa eklenen satır CRLF alır.
    func testEsitlikteEklenenSatirCrlfAlir() {
        let asil = "a\r\nb\r"
        let yeni = "a\nb\nc\n"
        let sonuc = satirSonlariniKoru(asil: asil, yeni: yeni, acilis: nil)
        XCTAssertEqual(Array(sonuc.utf8), Array("a\r\nb\rc\r\n".utf8))
    }

    // 2. Asil'de olmayan ama geri gelen satır, açılıştaki satır sonunu alır.
    func testGeriGelenSatirinAcilisSatirSonunuAlir() {
        let asil = "a\r\nc\r\n"
        let yeni = "a\nb\nc\nd\n"
        let acilis = "a\r\nb\nc\r\n"
        let sonuc = satirSonlariniKoru(asil: asil, yeni: yeni, acilis: acilis)
        XCTAssertEqual(Array(sonuc.utf8), Array("a\r\nb\nc\r\nd\r\n".utf8))
    }

    // 3. Asil'de eklenmiş, yeni'de olmayan satır her incelikte korunur.
    func testAsildeOlupYenideOlmayanSatirKorunur() {
        let taban = "a\nb\nc\nd\n"
        let asil = "a\nX\nb\nc\nd\n"
        let yeni = "a\nb\nc\nD\n"
        let beklenen = "a\nX\nb\nc\nD\n"
        for i in ikisi {
            XCTAssertEqual(birlestir(taban, asil: asil, yeni: yeni, i), beklenen)
        }
    }

    // 4. Sadece yeni metinde eklenmiş satır her incelikte sonuca girer.
    func testYenideEklenenSatirKorunur() {
        let taban = "a\nb\nc\nd\n"
        let asil = "a\nb\nc\nD\n"
        let yeni = "a\nY\nb\nc\nd\n"
        let beklenen = "a\nY\nb\nc\nD\n"
        for i in ikisi {
            XCTAssertEqual(birlestir(taban, asil: asil, yeni: yeni, i), beklenen)
        }
    }

    // 5. Aynı yere asil ve yeni ayrı satır eklediğinde yeni kazanır.
    func testAyniYereIkiEklemeYeniKazanir() {
        let taban = "a\nz\n"
        let asil = "a\nA\nz\n"
        let yeni = "a\nY\nz\n"
        let beklenen = "a\nY\nz\n"
        for i in ikisi {
            XCTAssertEqual(birlestir(taban, asil: asil, yeni: yeni, i), beklenen)
        }
    }

    // 6. Asil ve yeni aynı eklemeyi yaptığında satır iki kez yazılmaz.
    func testAyniEklemeIkiKezYazilmaz() {
        let taban = "a\nz\n"
        let metin = "a\nN\nz\n"
        for i in ikisi {
            XCTAssertEqual(birlestir(taban, asil: metin, yeni: metin, i), metin)
        }
    }

    // 7. Satır bazında aynı taban satırına asil ve yeni yazdıysa yeni kazanır.
    func testSatirIcindeCakismadaYeniKazanir() {
        let taban = "1\n2\n3\n4\n5\n6\n"
        let asil = "1\nA\nB\nC\nD\n6\n"
        let yeni = "1\nY\n3\n4\nZ\n6\n"
        let beklenen = "1\nY\n3\n4\nZ\n6\n"
        XCTAssertEqual(birlestir(taban, asil: asil, yeni: yeni, .satir), beklenen)
    }

    // 8. Karakter bazında asil'in ve yeni'nin ayrı ayrı ekledikleri harfler birleşir.
    func testKarakterIcindeIkiYondeEklemeBirlesir() {
        let taban = "abc\ndef\n"
        let asil = "Xbc\ndef!\n"
        let yeni = "abcY\nZdef\n"
        let beklenen = "XbcY\nZdef!\n"
        XCTAssertEqual(birlestir(taban, asil: asil, yeni: yeni, .karakter), beklenen)
    }

    // 9. Asil'de silinmiş satır, yeni'de kaldığı için geri getirilmez.
    func testAsildeSilinenSatirGeriGetirilmemeli() {
        let taban = "a\nb\nc\n"
        let asil = "a\nc\n"
        let yeni = "a\nb\nc\nson\n"
        let beklenen = "a\nc\nson\n"
        for i in ikisi {
            XCTAssertEqual(birlestir(taban, asil: asil, yeni: yeni, i), beklenen)
        }
    }

    // 10. Çakışan eklemede yeni kazanır, daha alttaki çakışmasız değişiklik korunur.
    func testCakismaliEklemeVeAlttakiDegisiklik() {
        let taban = "a\nb\nc\nd\ne\n"
        let asil = "a\nX\nb\nc\nd\ne\n"
        let yeni = "a\nY\nb\nc\nd\nE\n"
        let beklenen = "a\nY\nb\nc\nd\nE\n"
        for i in ikisi {
            XCTAssertEqual(birlestir(taban, asil: asil, yeni: yeni, i), beklenen)
        }
    }

    // 11. Satır bazında yeni satır sayısını artırırsa asil'in o bölgesi tamamen bırakılır.
    func testSatirIcindeSatirSayisiArtanYeniKazanir() {
        let taban = "1\n2\n3\n4\n5\n6\n"
        let asil = "1\nA\nB\nC\nD\n6\n"
        let yeni = "1\nY\n3\n4\nZ\nT\n6\n"
        let beklenen = "1\nY\n3\n4\nZ\nT\n6\n"
        XCTAssertEqual(birlestir(taban, asil: asil, yeni: yeni, .satir), beklenen)
    }
}
