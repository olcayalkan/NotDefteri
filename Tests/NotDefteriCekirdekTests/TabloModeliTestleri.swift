import XCTest
@testable import NotDefteriCekirdek

final class TabloModeliTestleri: XCTestCase {
    func testTekHucreDuzenlemesiDigerKaynaklariVeHizalamayiKorur() throws {
        let kaynak = "|  Ad | **Değer** |\r\n| :--- | ---: |\r\n| Bir | 1 |"
        var model = try XCTUnwrap(TabloModeli(markdown: kaynak))
        XCTAssertEqual(model.markdown(), kaynak)
        XCTAssertTrue(model.hucreyiGuncelle(satir: 1, sutun: 0, metin: "İki"))
        XCTAssertEqual(model.markdown(), kaynak.replacingOccurrences(of: "Bir", with: "İki"))
        XCTAssertEqual(model.hucre(satir: 0, sutun: 1), "**Değer**")
        XCTAssertFalse(model.hucreyiGuncelle(satir: 9, sutun: 0, metin: "Yok"))
    }

    func testLiteralAyiraclarBosBaslikVeYeniSatirYenidenAcilir() throws {
        var model = try XCTUnwrap(TabloModeli(markdown: "| Ad | Değer |\n| --- | --- |\n| Bir | 1 |\n"))
        XCTAssertTrue(model.hucreyiGuncelle(satir: 0, sutun: 0, metin: ""))
        let metin = "a|b\\c│d\nikinci"
        XCTAssertTrue(model.hucreyiGuncelle(satir: 1, sutun: 0, metin: metin))
        let tekrar = try XCTUnwrap(TabloModeli(markdown: model.markdown()))
        XCTAssertEqual(tekrar.hucre(satir: 1, sutun: 0), metin)
        XCTAssertEqual(tekrar.hucre(satir: 0, sutun: 0), "")
        XCTAssertEqual(markdownMetniUret(markdowndenAttributedStringUret(model.markdown())), model.markdown())
    }

    func testYazarkenHucreKenarBosluklariKaynakPaddinginiBuyutmez() throws {
        let kaynak = "| Ad | Değer |\n| --- | --- |\n| Bir | 1 |\n"
        var model = try XCTUnwrap(TabloModeli(markdown: kaynak))
        for _ in 0..<3 {
            XCTAssertTrue(model.hucreyiGuncelle(satir: 1, sutun: 0, metin: "Bir "))
            XCTAssertEqual(model.markdown(), kaynak)
            XCTAssertTrue(model.hucreyiGuncelle(satir: 1, sutun: 0, metin: "Bir İki"))
            XCTAssertEqual(model.markdown(), kaynak.replacingOccurrences(of: "Bir", with: "Bir İki"))
            XCTAssertTrue(model.hucreyiGuncelle(satir: 1, sutun: 0, metin: "Bir "))
            XCTAssertTrue(model.hucreyiGuncelle(satir: 1, sutun: 0, metin: "Bir"))
            XCTAssertEqual(model.markdown(), kaynak)
        }
        XCTAssertTrue(model.hucreyiGuncelle(satir: 1, sutun: 0, metin: "  başka söz\t"))
        XCTAssertEqual(model.markdown(), kaynak.replacingOccurrences(of: "Bir", with: "başka söz"))
    }

    func testSonKacisliBoruDisAyiracSanilmaz() throws {
        let kaynak = "A | B\\|\n--- | ---\nC | D\\|\n"
        let model = try XCTUnwrap(TabloModeli(markdown: kaynak))
        XCTAssertEqual(model.hucre(satir: 1, sutun: 1), "D|")
        XCTAssertEqual(markdownMetniUret(markdowndenAttributedStringUret(kaynak)), kaynak)
    }

    func testHucreAraligiUnicodeDikeyCizgiyiBolmez() throws {
        let model = try XCTUnwrap(TabloModeli(markdown: "| A | B |\n| --- | --- |\n| ş😀│ | son |\n"))
        let aralik = try XCTUnwrap(model.hucreAraligi(satir: 1, sutun: 0))
        XCTAssertEqual((model.gorsel().metin as NSString).substring(with: aralik), "ş😀│")
        XCTAssertNil(model.hucreAraligi(satir: 2, sutun: 0))
        let kopru = try XCTUnwrap(TabloModeli(oznitelik: model.oznitelikDegeri))
        XCTAssertEqual(kopru.markdown(), model.markdown())
    }

    func testGovdedekiSadeceCizgilerTabloVerisiOlarakKalir() throws {
        let kaynak = "| Durum | Değer |\n| --- | --- |\n| --- | --- |\n| tamam | evet |\n"
        let model = try XCTUnwrap(TabloModeli(markdown: kaynak))
        XCTAssertEqual(model.hucre(satir: 1, sutun: 0), "---")
        XCTAssertEqual(model.hucre(satir: 2, sutun: 1), "evet")
        XCTAssertEqual(markdownMetniUret(markdowndenAttributedStringUret(kaynak)), kaynak)
    }

    func testHerSatirAyraciBastaOrtadaSondaBrOlur() throws {
        let ayraclar: [(ad: String, ham: String)] = [
            ("LF", "\n"), ("VT", "\u{000B}"), ("FF", "\u{000C}"), ("CR", "\r"),
            ("NEL", "\u{0085}"), ("LS", "\u{2028}"), ("PS", "\u{2029}"), ("CRLF", "\r\n"),
        ]
        let kaynak = "| Ad | Değer |\n| --- | --- |\n| Bir | 1 |\n"
        for (ad, ham) in ayraclar {
            let konumlar: [(ad: String, metin: String, kaynakHucre: String, okunan: String)] = [
                ("başta", ham + "iki", "<br>iki", "\niki"),
                ("ortada", "bir" + ham + "iki", "bir<br>iki", "bir\niki"),
                ("sonda", "bir" + ham, "bir<br>", "bir\n"),
            ]
            for konum in konumlar {
                var model = try XCTUnwrap(TabloModeli(markdown: kaynak))
                XCTAssertTrue(model.hucreyiGuncelle(satir: 1, sutun: 0, metin: konum.metin),
                              "\(ad) \(konum.ad): güncelleme başarılı olmalı")
                // Kaynakta ham ayraç kalmaz; hücre yalnız `<br>` ile yazılır (CRLF de tek `<br>`).
                XCTAssertTrue(model.markdown().contains("| \(konum.kaynakHucre) | 1 |"),
                              "\(ad) \(konum.ad): \(model.markdown())")
                let tekrar = try XCTUnwrap(TabloModeli(markdown: model.markdown()))
                XCTAssertEqual(tekrar.hucre(satir: 1, sutun: 0), konum.okunan, "\(ad) \(konum.ad)")
                XCTAssertEqual(tekrar.hucre(satir: 1, sutun: 1), "1",
                               "\(ad) \(konum.ad): komşu hücre değişmemeli")
            }
        }
    }

    func testAyracArdindakiBirlesenIsaretlerSkalerOlarakKorunur() throws {
        let kaynak = "| Ad | Değer |\n| --- | --- |\n| Bir | 1 |\n"
        let onekler = ["|", "\\", "\n"]
        let isaretler = ["\u{0301}", "\u{FE0F}", "\u{200D}"]
        for onek in onekler {
            for isaret in isaretler {
                let metin = "a" + onek + isaret + "b"
                var model = try XCTUnwrap(TabloModeli(markdown: kaynak))
                XCTAssertTrue(model.hucreyiGuncelle(satir: 1, sutun: 0, metin: metin),
                              "işaret \(isaret.unicodeScalars.map { $0.value }): güncelleme başarılı olmalı")
                let tekrar = try XCTUnwrap(TabloModeli(markdown: model.markdown()))
                let okunan = try XCTUnwrap(tekrar.hucre(satir: 1, sutun: 0))
                XCTAssertEqual(Array(okunan.unicodeScalars), Array(metin.unicodeScalars))
                XCTAssertEqual(tekrar.hucre(satir: 1, sutun: 1), "1")
                // Görsel tek satır kalır, hücre sonu iki yönde aynı konuma eşlenir.
                XCTAssertEqual(tekrar.gorsel().metin.unicodeScalars.filter { $0 == "\n" }.count, 5)
                let son = (okunan as NSString).length
                let gorunenSon = try XCTUnwrap(tekrar.gorunenMetin(satir: 1, sutun: 0)) as NSString
                XCTAssertEqual(tekrar.hucreKonumundanGorunenKonumuna(satir: 1, sutun: 0, konum: son), gorunenSon.length)
                XCTAssertEqual(tekrar.gorunenKonumdanHucreKonumuna(satir: 1, sutun: 0, konum: gorunenSon.length), son)
                // Notun gerçek açılış yolu da tabloyu bölmeden aynı kaynağı verir.
                let belge = markdowndenAttributedStringUret(model.markdown())
                #if os(macOS)
                // macOS tabloyu düz Markdown olarak açar; model özniteliği yoktur.
                XCTAssertEqual(Array(markdownMetniUret(belge).unicodeScalars), Array(model.markdown().unicodeScalars))
                #else
                let acilan = try XCTUnwrap(TabloModeli(oznitelik: belge.attribute(kTabloModeliAnahtari, at: 0, effectiveRange: nil)))
                XCTAssertEqual(Array(try XCTUnwrap(acilan.hucre(satir: 1, sutun: 0)).unicodeScalars), Array(metin.unicodeScalars))
                #endif
            }
        }
    }

    func testRastgeleMetinlerHerZamanYenidenAcilir() throws {
        let kaynak = "| Ad | Değer |\n| --- | --- |\n| Bir | 1 |\n"
        // `<` üretilmediği için girdide düz `<br>` oluşamaz.
        let parcalar = ["a", "b", "c", "ş", "İ", "|", "\\", "\n", "\r", "\u{000B}", "\u{000C}",
                        "\u{0085}", "\u{2028}", "\u{2029}", "\r\n", "\u{0301}", "\u{FE0F}",
                        "\u{200D}", "│", "😀", "🚀"]
        let ayraclar: Set<UnicodeScalar> = ["\n", "\r", "\u{000B}", "\u{000C}",
                                            "\u{0085}", "\u{2028}", "\u{2029}"]
        var tohum: UInt64 = 0x5EED_2028
        func rasgele() -> UInt64 {
            tohum = tohum &* 6364136223846793005 &+ 1442695040888963407
            return tohum >> 33
        }
        for tur in 0..<250 {
            var parcaListesi: [String] = []
            let uzunluk = 1 + Int(rasgele() % 14)
            for _ in 0..<uzunluk {
                parcaListesi.append(parcalar[Int(rasgele() % UInt64(parcalar.count))])
            }
            // Kenarda boşluk/ayraç olmasın; kenar ayraçları ayrı testte sınanır.
            func kenarMi(_ parca: String) -> Bool {
                parca.unicodeScalars.allSatisfy { ayraclar.contains($0) }
            }
            if kenarMi(parcaListesi[0]) { parcaListesi[0] = "a" }
            if kenarMi(parcaListesi[parcaListesi.count - 1]) { parcaListesi[parcaListesi.count - 1] = "b" }
            let metin = parcaListesi.joined()
            var beklenenSkalerler: [UnicodeScalar] = []
            let skalerler = Array(metin.unicodeScalars)
            var indis = 0
            while indis < skalerler.count {
                let skaler = skalerler[indis]
                if skaler == "\r" {
                    beklenenSkalerler.append("\n")
                    if indis + 1 < skalerler.count, skalerler[indis + 1] == "\n" { indis += 1 }
                } else if ayraclar.contains(skaler) {
                    beklenenSkalerler.append("\n")
                } else {
                    beklenenSkalerler.append(skaler)
                }
                indis += 1
            }
            var model = try XCTUnwrap(TabloModeli(markdown: kaynak))
            XCTAssertTrue(model.hucreyiGuncelle(satir: 1, sutun: 0, metin: metin),
                          "tur \(tur): \(metin.unicodeScalars.map { $0.value })")
            let tekrar = try XCTUnwrap(TabloModeli(markdown: model.markdown()))
            let okunan = try XCTUnwrap(tekrar.hucre(satir: 1, sutun: 0))
            XCTAssertEqual(Array(okunan.unicodeScalars), beklenenSkalerler, "tur \(tur)")
            XCTAssertEqual(tekrar.hucre(satir: 1, sutun: 1), "1", "tur \(tur)")
        }
    }
}
