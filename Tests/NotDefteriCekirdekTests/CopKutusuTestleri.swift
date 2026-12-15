import XCTest
@testable import NotDefteriCekirdek

/// Uygulama içi çöp kutusu: silme, listeleme, geri yükleme, kalıcı silme ve temizlik.
final class CopKutusuTestleri: GeciciKokTestCase {

    private var cop: CopKutusu!

    override func setUpWithError() throws {
        try super.setUpWithError()
        cop = CopKutusu(kok: kok)
    }

    func testSilinenSayfaCopeTasinir() throws {
        try sayfaKur("Not", metin: "# Not\niçerik\n")
        let oge = try cop.sil(try dugum("Not"))

        XCTAssertFalse(varMi("Not"), "özgün yer boşalmalı")
        XCTAssertEqual(oge.ad, "Not")
        XCTAssertEqual(oge.bilgi.ozgunYol, "Not")
        XCTAssertEqual(try oku(try XCTUnwrap(oge.icerikURL)), "# Not\niçerik\n")
    }

    /// Çöp gizli klasörde durur; ağaçta sayfa olarak görünmemeli.
    func testCopAgactaGorunmez() throws {
        try sayfaKur("Not")
        try cop.sil(try dugum("Not"))
        XCTAssertTrue(agaciYukle(kok).isEmpty)
    }

    func testOgelerEnYeniOnceListelenir() throws {
        try sayfaKur("Eski")
        try sayfaKur("Yeni")
        // Tarih ISO 8601 ile saniye hassasiyetinde saklanıyor; aynı saniyedeki sıra belirsiz.
        let eski = try cop.sil(try dugum("Eski"))
        let yeni = try cop.sil(try dugum("Yeni"))
        try bilgiyiYaz(eski.klasor, ozgunYol: "Eski", tarih: Date().addingTimeInterval(-60))
        try bilgiyiYaz(yeni.klasor, ozgunYol: "Yeni", tarih: Date())

        let sonuc = try cop.ogeler()
        XCTAssertEqual(sonuc.ogeler.map(\.ad), ["Yeni", "Eski"])
        XCTAssertTrue(sonuc.hatalar.isEmpty, "\(sonuc.hatalar)")
    }

    func testGeriYuklemeOzgunYereDoner() throws {
        try sayfaKur("Ana/Alt", metin: "alt\n")
        let oge = try cop.sil(try dugum("Alt", try dugum("Ana").cocuklar))

        let url = try cop.geriYukle(oge)
        XCTAssertEqual(url.path, kok.appendingPathComponent("Ana/Alt/index.md").path)
        XCTAssertEqual(try oku(url), "alt\n")
        XCTAssertTrue(try cop.ogeler().ogeler.isEmpty)
    }

    func testOzgunYerDoluysaAdBenzersizlesir() throws {
        try sayfaKur("Not", metin: "silinen\n")
        let oge = try cop.sil(try dugum("Not"))
        try sayfaKur("Not", metin: "yeni\n")

        let url = try cop.geriYukle(oge)
        XCTAssertEqual(sayfaAdi(url), "Not (2)")
        XCTAssertEqual(try oku(url), "silinen\n")
        XCTAssertEqual(try oku(kok.appendingPathComponent("Not/index.md")), "yeni\n", "mevcut sayfa ezilmemeli")
    }

    /// Üst sayfa da silinmişse öğe köke döner; kaybolmamalı.
    func testUstSilinmisseKokeDoner() throws {
        try sayfaKur("Ana/Alt")
        let oge = try cop.sil(try dugum("Alt", try dugum("Ana").cocuklar))
        try fm.removeItem(at: kok.appendingPathComponent("Ana"))

        let url = try cop.geriYukle(oge)
        XCTAssertEqual(url.path, kok.appendingPathComponent("Alt/index.md").path)
    }

    func testEskiDuzenNotVeAltKlasoruBirlikteGeriGelir() throws {
        try duzNotKur("Duz", metin: "düz\n")
        try sayfaKur("Duz/Cocuk")
        let oge = try cop.sil(try dugum("Duz"))
        XCTAssertFalse(varMi("Duz.md"))
        XCTAssertFalse(varMi("Duz"))

        let url = try cop.geriYukle(oge)
        XCTAssertEqual(url.lastPathComponent, "Duz.md")
        XCTAssertEqual(try oku(url), "düz\n")
        XCTAssertTrue(varMi("Duz/Cocuk/index.md"))
    }

    func testIkinciGeriYuklemeHataVerir() throws {
        try sayfaKur("Not")
        let oge = try cop.sil(try dugum("Not"))
        try cop.geriYukle(oge)
        XCTAssertThrowsError(try cop.geriYukle(oge))
    }

    func testKaliciSil() throws {
        try sayfaKur("Not")
        let oge = try cop.sil(try dugum("Not"))
        try cop.kaliciSil(oge)

        XCTAssertFalse(fm.fileExists(atPath: oge.klasor.path))
        XCTAssertTrue(try cop.ogeler().ogeler.isEmpty)
    }

    func testTemizlikYeniOgeleriKorur() throws {
        try sayfaKur("Not")
        try cop.sil(try dugum("Not"))

        XCTAssertTrue(cop.temizle(eskiOlanlar: true).isEmpty)
        XCTAssertEqual(try cop.ogeler().ogeler.count, 1, "30 günden yeni öğe kalmalı")
    }

    func testOtuzGunlukOgeTemizlenir() throws {
        try sayfaKur("Not")
        let oge = try cop.sil(try dugum("Not"))
        try bilgiyiYaz(oge.klasor, ozgunYol: "Not", tarih: Date().addingTimeInterval(-31 * 24 * 3600))

        XCTAssertTrue(cop.temizle(eskiOlanlar: true).isEmpty)
        XCTAssertTrue(try cop.ogeler().ogeler.isEmpty)
    }

    func testBosaltmaHepsiniSiler() throws {
        for ad in ["A", "B"] { try sayfaKur(ad); try cop.sil(try dugum(ad)) }
        XCTAssertTrue(cop.temizle(eskiOlanlar: false).isEmpty)
        XCTAssertTrue(try cop.ogeler().ogeler.isEmpty)
    }

    /// Elle bozulmuş bilgi dosyası geri yüklemede kök dışına yazdırmamalı.
    func testKokDisiOzgunYolReddedilir() throws {
        try sayfaKur("Not")
        let oge = try cop.sil(try dugum("Not"))
        try bilgiyiYaz(oge.klasor, ozgunYol: "../disari", tarih: Date())

        let sonuc = try cop.ogeler()
        XCTAssertTrue(sonuc.ogeler.isEmpty)
        XCTAssertEqual(sonuc.hatalar.count, 1, "bozuk öğe listeyi düşürmemeli, hata olarak bildirilmeli")
        XCTAssertThrowsError(try cop.geriYukle(oge))
    }

    func testGizliKlasorSilinemez() throws {
        let gizli = kok.appendingPathComponent(".gizli")
        try fm.createDirectory(at: gizli, withIntermediateDirectories: true)
        XCTAssertThrowsError(try cop.sil(AgacDugumu(icerikURL: nil, klasorURL: gizli)))
        XCTAssertTrue(fm.fileExists(atPath: gizli.path))
    }

    /// 255 baytlık adlar da çöpe girebilmeli; zarf adı sayfa adını taşımadığından sınır aşılmaz.
    func testUzunAdliSayfalarSilinirListelenirVeAyniAdlaGeriYuklenir() throws {
        for ad in [String(repeating: "a", count: 255), String(repeating: "ş", count: 127)] {
            try sayfaKur(ad, metin: "uzun\n")
            let oge = try cop.sil(try dugum(ad))
            XCTAssertFalse(varMi(ad), "özgün yer boşalmalı")

            let liste = try cop.ogeler()
            XCTAssertEqual(liste.ogeler.map(\.ad), [ad])
            XCTAssertTrue(liste.hatalar.isEmpty, "\(liste.hatalar)")

            let url = try cop.geriYukle(oge)
            XCTAssertEqual(sayfaAdi(url), ad)
            XCTAssertEqual(try oku(url), "uzun\n")
        }
    }

    func testArkaArkayaSilinenAyniAdliSayfalarAyriZarflardaDurur() throws {
        let ad = String(repeating: "a", count: 255)
        try sayfaKur(ad, metin: "bir\n")
        let bir = try cop.sil(try dugum(ad))
        try sayfaKur(ad, metin: "iki\n")
        let iki = try cop.sil(try dugum(ad))

        XCTAssertNotEqual(bir.klasor, iki.klasor)
        let sonuc = try cop.ogeler()
        XCTAssertEqual(Set(sonuc.ogeler.map(\.klasor.lastPathComponent)),
                       [bir.klasor.lastPathComponent, iki.klasor.lastPathComponent])
        XCTAssertEqual(Set(try sonuc.ogeler.map { try oku(XCTUnwrap($0.icerikURL)) }), ["bir\n", "iki\n"])
        XCTAssertTrue(sonuc.hatalar.isEmpty, "\(sonuc.hatalar)")
    }

    /// Özgün yer doluyken eklenen " (2)" taban adı Character sınırından kısaltır.
    func testYeriDoluUzunAdliSayfaKisaltilmisAdlaGeriYuklenir() throws {
        let durumlar = [
            (ad: String(repeating: "a", count: 255), beklenen: String(repeating: "a", count: 251) + " (2)"),
            // "ı" iki bayttır ve ayrışmaz; "ş" macOS diskinde ayrışık biçimde dönüp beklenen uzunluğu değiştirir.
            (ad: String(repeating: "ı", count: 127), beklenen: String(repeating: "ı", count: 125) + " (2)"),
            // Kesim yerinde kalan boşluk atılır; birleşik emoji (18 bayt) ortasından bölünmez.
            (ad: String(repeating: "b", count: 250) + " cccc", beklenen: String(repeating: "b", count: 250) + " (2)"),
            (ad: String(repeating: "👩‍👩‍👧", count: 14), beklenen: String(repeating: "👩‍👩‍👧", count: 13) + " (2)"),
        ]
        for durum in durumlar {
            try sayfaKur(durum.ad, metin: "silinen\n")
            let oge = try cop.sil(try dugum(durum.ad))
            try sayfaKur(durum.ad, metin: "yeni\n")

            let url = try cop.geriYukle(oge)
            XCTAssertEqual(sayfaAdi(url), durum.beklenen)
            XCTAssertLessThanOrEqual(sayfaAdi(url).utf8.count, 255)
            XCTAssertEqual(try oku(url), "silinen\n")
            XCTAssertEqual(try oku(kok.appendingPathComponent(durum.ad).appendingPathComponent(kIcerikDosyaAdi)), "yeni\n",
                           "mevcut sayfa ezilmemeli")
        }
    }

    /// Eski düzende ".md" uzantısı da 255 bayt sınırına dahildir.
    func testYeriDoluUzunAdliEskiDuzNotKisaltilmisAdlaGeriYuklenir() throws {
        let ad = String(repeating: "a", count: 252)
        try duzNotKur(ad, metin: "silinen\n")
        let oge = try cop.sil(try dugum(ad))
        try duzNotKur(ad, metin: "yeni\n")

        let url = try cop.geriYukle(oge)
        XCTAssertEqual(url.lastPathComponent, String(repeating: "a", count: 248) + " (2).md")
        XCTAssertLessThanOrEqual(url.lastPathComponent.utf8.count, 255)
        XCTAssertEqual(try oku(url), "silinen\n")
        XCTAssertEqual(try oku(kok.appendingPathComponent(ad + ".md")), "yeni\n", "mevcut not ezilmemeli")
    }

    /// Eski zarf biçimi (`<damga>-<ad>`) hâlâ listelenmeli ve geri yüklenmeli.
    func testEskiBicimZarfListelenirVeGeriYuklenir() throws {
        try sayfaKur("Not", metin: "eski zarf\n")
        let oge = try cop.sil(try dugum("Not"))
        let eskiZarf = kok.appendingPathComponent(".cop", isDirectory: true)
            .appendingPathComponent("1234567890-Not", isDirectory: true)
        try fm.moveItem(at: oge.klasor, to: eskiZarf)

        let sonuc = try cop.ogeler()
        XCTAssertEqual(sonuc.ogeler.map(\.ad), ["Not"])
        XCTAssertTrue(sonuc.hatalar.isEmpty, "\(sonuc.hatalar)")

        let url = try cop.geriYukle(try XCTUnwrap(sonuc.ogeler.first))
        XCTAssertEqual(url.path, kok.appendingPathComponent("Not/index.md").path)
        XCTAssertEqual(try oku(url), "eski zarf\n")
    }

    private func bilgiyiYaz(_ klasor: URL, ozgunYol: String, tarih: Date) throws {
        let kodlayici = JSONEncoder()
        kodlayici.dateEncodingStrategy = .iso8601
        let bilgi = CopBilgisi(ozgunYol: ozgunYol, silinmeTarihi: tarih, icerikDosyasi: kIcerikDosyaAdi)
        try kodlayici.encode(bilgi).write(to: klasor.appendingPathComponent(".cop-bilgi.json"))
    }
}
