import XCTest
@testable import NotDefteriCekirdek

final class TabloSarilanTestleri: XCTestCase {
    private let kaynak =
        "| Özellik Adı | Linux GTK4 Durumu ve Detaylı Açıklama | Beklenen Görünüm |\n" +
        "| --- | --- | --- |\n" +
        "| Tablo Hücre Düzenleme | Pencere daraldığında uzun metinli sütunların sarılması veya taşması | Yatayda pencereye sığar |\n" +
        "| Punto Ölçekleme | 24pt ve 28pt metinlerde satır yüksekliği ve kırpılma | Harflerin altı kesilmez |\n"

    private func parcaMetni(_ gorsel: TabloGorsel, _ parca: TabloHucreParcasi) -> String {
        (gorsel.metin as NSString).substring(with: parca.gorselAralik)
    }
    private func kaynakMetni(_ hucre: String, _ parca: TabloHucreParcasi) -> String {
        (hucre as NSString).substring(with: parca.kaynakAralik)
    }

    func testSinirsizCiktiEskiyleBirebirAyni() {
        let sinirsiz = tabloGorunumunuUret(baslik: ["Ad", "Değer"], govde: [["Bir", "1"]])
        XCTAssertEqual(sinirsiz.metin,
                       "┌──────┬───────┐\n│ Ad   │ Değer │\n├──────┼───────┤\n│ Bir  │ 1     │\n└──────┴───────┘\n")
        XCTAssertEqual(sinirsiz.satirTurleri, [.cerceve, .baslik, .cerceve, .govde, .cerceve])
        XCTAssertEqual(tabloGorunumunuUret(baslik: ["Ad", "Değer"], govde: [["Bir", "1"]],
                                           enCokKarakterSutunu: nil).metin, sinirsiz.metin)
        XCTAssertEqual(tabloGorunumunuUret(baslik: ["Ad", "Değer"], govde: [["Bir", "1"]],
                                           enCokKarakterSutunu: 10_000).metin, sinirsiz.metin,
                       "sığan doğal genişlik sınıra rağmen değişmemeli")
        XCTAssertEqual(sinirsiz.genislikler, [4, 5])
    }

    func testSinirdaHerSatirSiniriAsmazVeCerceveHizalidir() throws {
        let model = try XCTUnwrap(TabloModeli(markdown: kaynak, enCokKarakterSutunu: 40))
        let gorsel = model.gorsel()
        let satirlar = gorsel.metin.split(separator: "\n", omittingEmptySubsequences: false).dropLast()
        XCTAssertGreaterThan(satirlar.count, 6, "uzun hücreler birden çok görsel satıra sarılmalı")
        for satir in satirlar {
            XCTAssertLessThanOrEqual(tabloGoruntuGenisligi(String(satir)), 40, String(satir))
        }
        func ayiraclar(_ satir: Substring) -> [Int] {
            let isaretler: Set<Character> = ["│", "┌", "┐", "├", "┤", "└", "┘", "┬", "┼", "┴"]
            return satir.enumerated().compactMap { isaretler.contains($0.element) ? $0.offset : nil }
        }
        let ilk = ayiraclar(satirlar.first!)
        XCTAssertEqual(ilk.count, 4)
        for satir in satirlar { XCTAssertEqual(ayiraclar(satir), ilk, String(satir)) }
        XCTAssertEqual(gorsel.satirTurleri.count, satirlar.count)
    }

    func testSarilanHucrelerdeKarakterKaybolmaz() throws {
        let model = try XCTUnwrap(TabloModeli(markdown: kaynak, enCokKarakterSutunu: 34))
        let gorsel = model.gorsel()
        for satir in 0..<model.satirSayisi {
            for sutun in 0..<model.sutunSayisi {
                let beklenen = model.hucre(satir: satir, sutun: sutun)!
                let parcalar = try XCTUnwrap(model.hucreParcalari(satir: satir, sutun: sutun))
                XCTAssertFalse(parcalar.isEmpty)
                let kaynakBir = parcalar.map { kaynakMetni(beklenen.replacingOccurrences(of: "\n", with: "<br>"), $0) }.joined()
                XCTAssertEqual(kaynakBir, beklenen.replacingOccurrences(of: "\n", with: "<br>"),
                               "parçaların birleşimi hücre metnini vermeli (\(satir),\(sutun))")
                // Görsel: kaynak dilimin çizilen ön eki; kesim boşluğu kaynakta kalır ama
                // çizilmez, hiçbir görsel satır boşlukla başlamaz, sütun kaymaz.
                let gorselBir = parcalar.map { parcaMetni(gorsel, $0) }.joined()
                let gorunenHucre = beklenen.replacingOccurrences(of: "\n", with: "<br>")
                let beklenenGorsel = parcalar.map { parca -> String in
                    let dilim = kaynakMetni(gorunenHucre, parca)
                    let sondaki = dilim.reversed().prefix(while: { $0 == " " }).count
                    return String(dilim.prefix(dilim.count - sondaki))
                }.joined()
                XCTAssertEqual(gorselBir, beklenenGorsel, "görsel parça kaynak diliminin boşluksuz ön eki olmalı")
                for parca in parcalar {
                    XCTAssertFalse(parcaMetni(gorsel, parca).hasPrefix(" "),
                                   "görsel parça boşlukla başlamamalı (\(satir),\(sutun))")
                }
                // Kesintisiz dilimler: her parçanın kaynak aralığı bir öncekini izler.
                var son = 0
                for parca in parcalar {
                    XCTAssertEqual(parca.kaynakAralik.location, son)
                    son = NSMaxRange(parca.kaynakAralik)
                }
                XCTAssertEqual(son, (beklenen.replacingOccurrences(of: "\n", with: "<br>") as NSString).length)
            }
        }
    }

    func testTamSiganSozcukAltSatıraInmez() throws {
        // 7 genişliğinde "abc def" tam sığar; sonraki boşluk onu geri itmemeli.
        let gorsel = tabloGorunumunuUret(baslik: ["abc def ghi", "B"], govde: [["abc def", "y"]], enCokKarakterSutunu: 18)
        XCTAssertEqual(gorsel.genislikler, [7, 4])
        let parcalar = gorsel.hucreParcalari[0][0]
        XCTAssertEqual(parcaMetni(gorsel, parcalar[0]), "abc def")
        let govdeParcalari = gorsel.hucreParcalari[1][0]
        XCTAssertEqual(govdeParcalari.count, 1, "\"abc def\" tek parçada kalmalı")
        XCTAssertEqual(parcaMetni(gorsel, govdeParcalari[0]), "abc def")
    }

    func testUzunSozcukKarakterSinirindaBolunur() {
        let kelime = String(repeating: "a", count: 24)
        let gorsel = tabloGorunumunuUret(baslik: ["A", "B"], govde: [[kelime, "x"]], enCokKarakterSutunu: 16)
        let parcalar = gorsel.hucreParcalari[1][0]
        XCTAssertGreaterThan(parcalar.count, 1)
        XCTAssertEqual(parcalar.map { parcaMetni(gorsel, $0) }.joined(), kelime, "hiçbir karakter kaybolmamalı")
        for parca in parcalar {
            XCTAssertLessThanOrEqual(tabloGoruntuGenisligi(parcaMetni(gorsel, parca)), gorsel.genislikler[0])
        }
        // Kesintisiz: parçalar bitişik.
        var son = 0
        for parca in parcalar { XCTAssertEqual(parca.kaynakAralik.location, son); son = NSMaxRange(parca.kaynakAralik) }
    }

    func testEmojiVeCJKBolunmez() {
        let hucre = "ş😀│ ve 日本語テストです 👩🏽‍💻 son"
        let gorsel = tabloGorunumunuUret(baslik: ["A", "B"], govde: [[hucre, "x"]], enCokKarakterSutunu: 20)
        let parcalar = gorsel.hucreParcalari[1][0]
        XCTAssertGreaterThan(parcalar.count, 1)
        XCTAssertEqual(parcalar.map { kaynakMetni(hucre, $0) }.joined(), hucre)
        for parca in parcalar {
            let dilim = kaynakMetni(hucre, parca)
            let sondaki = dilim.reversed().prefix(while: { $0 == " " }).count
            XCTAssertEqual(parcaMetni(gorsel, parca), String(dilim.prefix(dilim.count - sondaki)),
                           "görsel dilim kaynak diliminin boşluksuz ön eki olmalı")
        }
    }

    func testKesimBosluguCizilmezVeSutunKaymaz() {
        // "Beklenen" sütuna tam sığar; ardındaki boşluk sonraki görsel satırda çizilirse
        // " Görsel" olup sütun kayıyordu. Boşluk kaynakta kalmalı, görselde çizilmemeli.
        let hucre = "Beklenen Görsel Davranış"
        let gorsel = tabloGorunumunuUret(baslik: ["Başlık", "B"], govde: [[hucre, "x"]],
                                         enCokKarakterSutunu: 19)
        XCTAssertEqual(gorsel.genislikler, [8, 4])
        let parcalar = gorsel.hucreParcalari[1][0]
        XCTAssertGreaterThan(parcalar.count, 1)
        XCTAssertEqual(parcalar.map { kaynakMetni(hucre, $0) }.joined(), hucre,
                       "kesim boşluğu kaynak eşlemesinde kaybolmamalı")
        XCTAssertEqual(kaynakMetni(hucre, parcalar[0]), "Beklenen ")
        XCTAssertEqual(parcaMetni(gorsel, parcalar[0]), "Beklenen")
        XCTAssertTrue(kaynakMetni(hucre, parcalar[1]).hasPrefix("Görsel"))
        for parca in parcalar {
            XCTAssertFalse(parcaMetni(gorsel, parca).hasPrefix(" "), "görsel satır boşlukla başlamamalı")
        }
        // Görsel ikinci satırda sözcük, ilk satırdakiyle aynı sütunda başlamalı.
        let satirlar = gorsel.metin.split(separator: "\n", omittingEmptySubsequences: false).dropLast()
        let govdeSatirlari = satirlar.filter { $0.hasPrefix("│") && $0.contains("Görsel") }
        XCTAssertEqual(govdeSatirlari.count, 1)
        XCTAssertTrue(govdeSatirlari[0].hasPrefix("│ Görsel "), "\(govdeSatirlari[0])")
    }

    func testBosHucreKacisliBoruVeBr() throws {
        let md = "| A | B |\n| --- | --- |\n| satır<br>ikinci | a\\|b |\n|  |  |\n"
        let model = try XCTUnwrap(TabloModeli(markdown: md, enCokKarakterSutunu: 18))
        XCTAssertEqual(model.hucre(satir: 1, sutun: 0), "satır\nikinci")
        XCTAssertEqual(model.hucre(satir: 1, sutun: 1), "a|b")
        XCTAssertEqual(model.hucre(satir: 2, sutun: 0), "")
        let gorsel = model.gorsel()
        let parcalar = try XCTUnwrap(model.hucreParcalari(satir: 1, sutun: 0))
        XCTAssertEqual(parcalar.map { kaynakMetni("satır<br>ikinci", $0) }.joined(), "satır<br>ikinci")
        let bosParcalar = try XCTUnwrap(model.hucreParcalari(satir: 2, sutun: 0))
        XCTAssertEqual(bosParcalar.first?.gorselAralik.length, 0)
        // `<br>` ortalaması: görünen konum 9 (satır + <br>) ↔ hucre konumu 6 (satır + \n).
        XCTAssertEqual(model.gorunenKonumdanHucreKonumuna(satir: 1, sutun: 0, konum: 9), 6)
        XCTAssertEqual(model.hucreKonumundanGorunenKonumuna(satir: 1, sutun: 0, konum: 6), 9)
        XCTAssertEqual(model.gorunenKonumdanHucreKonumuna(satir: 1, sutun: 0, konum: 4), 4)
        XCTAssertEqual(model.hucreKonumundanGorunenKonumuna(satir: 1, sutun: 0, konum: 4), 4)
        // Boş hücrenin görsel konumu o hücreye eşlenir.
        let bos = try XCTUnwrap(model.hucreKonumu(gorselKonumu: bosParcalar[0].gorselAralik.location - 1))
        XCTAssertEqual(bos.satir, 2); XCTAssertEqual(bos.sutun, 0)
        _ = gorsel
    }

    func testHucreKonumuSariliParcadanDogruHucreye() throws {
        let model = try XCTUnwrap(TabloModeli(markdown: kaynak, enCokKarakterSutunu: 30))
        let parcalar = try XCTUnwrap(model.hucreParcalari(satir: 1, sutun: 1))
        XCTAssertGreaterThan(parcalar.count, 1)
        let ikinci = parcalar[1]
        let bilgi = try XCTUnwrap(model.hucreKonumu(gorselKonumu: ikinci.gorselAralik.location + 1))
        XCTAssertEqual(bilgi.satir, 1); XCTAssertEqual(bilgi.sutun, 1)
        XCTAssertEqual(bilgi.parcaIndeksi, 1)
        XCTAssertEqual(bilgi.gorunenKonumu, ikinci.kaynakAralik.location + 1)
        // İlk parçada da aynı hücre.
        let ilkBilgi = try XCTUnwrap(model.hucreKonumu(gorselKonumu: parcalar[0].gorselAralik.location))
        XCTAssertEqual(ilkBilgi.parcaIndeksi, 0)
        XCTAssertEqual(ilkBilgi.gorunenKonumu, parcalar[0].kaynakAralik.location)
        // İlk parça aralığı eski API ile aynı.
        XCTAssertEqual(model.hucreAraligi(satir: 1, sutun: 1), parcalar[0].gorselAralik)
        // Çerçeve satırı (ilk satır) hücre değildir.
        XCTAssertNil(model.hucreKonumu(gorselKonumu: 2))
        XCTAssertNil(model.hucreKonumu(gorselKonumu: -1))
        XCTAssertNil(model.hucreKonumu(gorselKonumu: 10_000))
    }

    func testSinirOznitelikteTasinirVeDuzenlemedeKorunur() throws {
        var model = try XCTUnwrap(TabloModeli(markdown: "| A | B |\n| --- | --- |\n| uzun bir hücre metni | kısa |\n",
                                              enCokKarakterSutunu: 20))
        XCTAssertEqual(model.oznitelikDegeri["enCokKarakterSutunu"], "20")
        let kopru = try XCTUnwrap(TabloModeli(oznitelik: model.oznitelikDegeri))
        XCTAssertEqual(kopru.enCokKarakterSutunu, 20)
        XCTAssertEqual(kopru.gorsel().metin, model.gorsel().metin)
        let sinirsiz = model.sinirlayarak(nil)
        XCTAssertNil(sinirsiz.enCokKarakterSutunu)
        XCTAssertEqual(sinirsiz.markdown(), model.markdown())
        XCTAssertNotEqual(sinirsiz.gorsel().metin, model.gorsel().metin)
        XCTAssertTrue(model.hucreyiGuncelle(satir: 1, sutun: 0, metin: "daha da uzun bir hücre metni buraya"))
        XCTAssertEqual(model.enCokKarakterSutunu, 20, "hücre düzenlemesi sınırı korumalı")
        XCTAssertEqual(model.markdown(), "| A | B |\n| --- | --- |\n| daha da uzun bir hücre metni buraya | kısa |\n")
    }

    func testSirilAdiCokKucukseDogalGenislikKalir() {
        let sinirsiz = tabloGorunumunuUret(baslik: ["Özellik Adı", "Açıklama"], govde: [["bir hücre", "iki hücre"]])
        let minik = tabloGorunumunuUret(baslik: ["Özellik Adı", "Açıklama"], govde: [["bir hücre", "iki hücre"]],
                                        enCokKarakterSutunu: 5)
        XCTAssertEqual(minik.metin, sinirsiz.metin, "hiçbir sınır sığmıyorsa yatay kaydırma kalmalı")
        XCTAssertEqual(minik.genislikler, sinirsiz.genislikler)
    }

    func testSatirTurleriSarilanSatirlarinHepsineUygulanir() {
        let gorsel = tabloGorunumunuUret(baslik: ["Çok Uzun Bir Başlık Metni Burada", "Kısa"],
                                        govde: [["gövde hücresi de epey uzundur burada", "x"],
                                                ["ikinci gövde satırı da uzun uzundur", "y"]],
                                        enCokKarakterSutunu: 24)
        let satirlar = gorsel.metin.split(separator: "\n", omittingEmptySubsequences: false).dropLast()
        XCTAssertEqual(gorsel.satirTurleri.count, satirlar.count)
        XCTAssertEqual(gorsel.satirTurleri.first, .cerceve)
        XCTAssertEqual(gorsel.satirTurleri.last, .cerceve)
        // Başlık en az iki görsel satır; hepsi .baslik.
        let baslikSayisi = gorsel.satirTurleri.filter { $0 == .baslik }.count
        XCTAssertGreaterThan(baslikSayisi, 1)
        XCTAssertEqual(gorsel.hucreParcalari.count, 3, "başlık + iki gövde mantıksal satırı")
        // Çerçeveler yalnızca üstte, başlık altında ve en altta; aralarındaki türler blok blok.
        let cerceveler = gorsel.satirTurleri.indices.filter { gorsel.satirTurleri[$0] == .cerceve }
        XCTAssertEqual(cerceveler.count, 3)
        XCTAssertEqual(cerceveler[0], 0)
        XCTAssertEqual(cerceveler[1], 1 + baslikSayisi)
        XCTAssertEqual(cerceveler[2], gorsel.satirTurleri.count - 1)
        let govdeAraligi = (cerceveler[1] + 1)..<cerceveler[2]
        let govdeTurler = govdeAraligi.map { gorsel.satirTurleri[$0] }
        XCTAssertTrue(govdeTurler.contains(.govde) && govdeTurler.contains(.govdeAlternatif), "\(govdeTurler)")
        XCTAssertEqual(govdeTurler.first, .govde)
        XCTAssertEqual(govdeTurler.last, .govdeAlternatif)
    }

    func testSarilmisTabloMarkdownGidisDonusu() throws {
        let md = "|  Ad | **Değer** |\n| :--- | ---: |\n| çok uzun bir hücre | a\\|b |\n"
        let model = try XCTUnwrap(TabloModeli(markdown: md, enCokKarakterSutunu: 22))
        let belge = NSMutableAttributedString(string: "önce\n\n")
        belge.append(tabloModeliGorseliUret(model, kimlik: "tablo-1"))
        belge.append(NSAttributedString(string: "sonra\n"))
        XCTAssertEqual(markdownMetniUret(belge), "önce\n\n" + md + "sonra\n",
                       "sarılan görselden değil kaynak Markdown'dan gidilmeli; fazladan satır yok")
        // Kısmi seçim (yalnız ilk görsel satır) bütün tabloyu üretmemeli.
        let parca = belge.attributedSubstring(from: NSRange(location: 7, length: 10))
        XCTAssertNotEqual(markdownMetniUret(parca), md)
    }

    func testSarilmisGorseldekiDuzenlemeKaydaGirer() throws {
        let md = "| Ad | Değer |\n| --- | --- |\n| çok uzun bir hücre değeri | kısa |\n"
        for sinir in [18, nil] as [Int?] {
            let model = try XCTUnwrap(TabloModeli(markdown: md, enCokKarakterSutunu: sinir))
            let belge = NSMutableAttributedString(string: "önce\n\n")
            belge.append(tabloModeliGorseliUret(model, kimlik: "tablo-1"))
            belge.append(NSAttributedString(string: "sonra\n"))
            // Görseli doğrudan değiştir (programatik yolun modeli atlatan hâli).
            let ns = belge.string as NSString
            let hedef = ns.range(of: "hücre")
            XCTAssertNotEqual(hedef.location, NSNotFound)
            belge.replaceCharacters(in: hedef, with: "kalın")
            let kayit = markdownMetniUret(belge)
            XCTAssertTrue(kayit.contains("| çok uzun bir kalın değeri |"),
                          "görseldeki sözcük kayda girmeli (sınır: \(String(describing: sinir))):\n\(kayit)")
            XCTAssertFalse(kayit.contains("hücre değeri"), "eski kaynak sessizce kullanılmamalı")
            XCTAssertFalse(tabloUyumsuzlukVarMi(belge), "kurtarılabilen uyumsuzluk kayıt bekçisini durdurmamalı")
        }
    }

    func testKurtarilamayanUyumsuzlukHamMetniKorurVeIsaretlenir() throws {
        let md = "| Ad | Değer |\n| --- | --- |\n| çok uzun bir hücre değeri | kısa |\n"
        let model = try XCTUnwrap(TabloModeli(markdown: md, enCokKarakterSutunu: 18))
        let belge = NSMutableAttributedString(string: "önce\n\n")
        belge.append(tabloModeliGorseliUret(model, kimlik: "tablo-1"))
        belge.append(NSAttributedString(string: "sonra\n"))
        XCTAssertFalse(tabloUyumsuzlukVarMi(belge), "tutarlı tablo işaretlenmemeli")
        let ns = belge.string as NSString
        // Çerçeveyi boz ve hücreye sözcük ekle: kurtarma çalışmaz, metin kaybolmamalı.
        belge.replaceCharacters(in: ns.range(of: "┌"), with: "X")
        let ns2 = belge.string as NSString
        belge.replaceCharacters(in: ns2.range(of: "hücre"), with: "kalın")
        XCTAssertTrue(tabloUyumsuzlukVarMi(belge), "kurtarılamayan uyumsuzluk kayıt bekçisine işaretlenmeli")
        let kayit = markdownMetniUret(belge)
        XCTAssertTrue(kayit.contains("kalın"), "ham görseldeki metin korunmalı:\n\(kayit)")
    }
}
