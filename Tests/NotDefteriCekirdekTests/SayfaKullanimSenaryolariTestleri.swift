import XCTest
@testable import NotDefteriCekirdek

/// Clean Architecture katmanları: data source → depo → use case → konteyner.
final class SayfaKullanimSenaryolariTestleri: GeciciKokTestCase {
    private struct SahteKaynak: SayfaKaynagi {
        let sonuc: Result<String, DosyaIstisnasi>
        func oku(_ url: URL) throws -> String { try sonuc.get() }
    }

    func testSayfayiAcHamUstbilgiVeGovdeyiVerir() throws {
        let url = try sayfaKur("Proje", metin: "---\nicon: 📘\n---\n# Başlık\n")
        let sayfa = try BagimlilikKonteyneri().sayfayiAc(url).get()
        XCTAssertEqual(sayfa.ham, "---\nicon: 📘\n---\n# Başlık\n")
        XCTAssertEqual(sayfa.govde, "# Başlık\n")
        XCTAssertEqual(sayfa.ustbilgi, sayfaUstbilgisiniAyir(sayfa.ham).bilgi)
    }

    func testOkunamayanSayfaBasarisizlikDoner() {
        let depo = SayfaDeposuImpl(kaynak: SahteKaynak(sonuc: .failure(.okunamadi(kok, neden: "yok"))))
        XCTAssertEqual(SayfayiAc(depo: depo)(kok), .failure(.dosya("yok")))
        let gercek = BagimlilikKonteyneri().sayfayiAc(kok.appendingPathComponent("olmayan.md"))
        guard case .failure = gercek else { return XCTFail("olmayan dosya açılmamalı") }
    }

    func testSayfayiKaydetYalnizcaYazilincaGecmiseEkler() throws {
        let url = try sayfaKur("Not")
        var gecmis: [String] = []
        let kaydet = SayfayiKaydet(gecmiseEkle: { metin, _ in gecmis.append(metin) })
        let kaydedici = NotKaydedici()
        XCTAssertEqual(kaydet(.init(metin: "bir\n", url: url, mevcutURL: url, kaydedici: kaydedici)), .yazildi)
        XCTAssertEqual(kaydet(.init(metin: "bir\n", url: url, mevcutURL: url, kaydedici: kaydedici)), .gerekmedi)
        XCTAssertEqual(gecmis, ["bir\n"])
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "bir\n")
    }

    // MARK: Dış değişiklik

    private func gecmisMetinleri(_ icerik: URL) -> [String] {
        let bekle = expectation(description: "geçmiş listesi")
        var metinler: [String] = []
        SayfaGecmisi.listele(icerik) { surumler in
            metinler = surumler.compactMap { try? SayfaGecmisi.surumMetniniOku($0, kok: self.kok) }
            bekle.fulfill()
        }
        wait(for: [bekle], timeout: 5)
        return metinler
    }

    func testDisDegisiklikEzilmezGecmiseGirer() throws {
        let url = try sayfaKur("Not", metin: "ilk\n")
        let kaydedici = NotKaydedici()
        kaydedici.sifirla(sonYazilan: "ilk\n")
        kaydedici.degisiklikIsaretle()
        try "disaridan\n".write(to: url, atomically: true, encoding: .utf8)

        XCTAssertEqual(SayfayiKaydet()(.init(metin: "bizim\n", url: url, mevcutURL: url, kaydedici: kaydedici)),
                       .yazildiDisSurumGecmiste)
        XCTAssertEqual(try oku(url), "bizim\n")
        XCTAssertFalse(kaydedici.duzenlendiMi)
        XCTAssertTrue(gecmisMetinleri(url).contains("disaridan\n"), "dış sürüm geçmişte olmalı")
    }

    /// Son sürüm 10 dakika içinde ve fark %20 altında olsa da dış sürüm zorla geçmişe girer.
    func testKucukDisDegisiklikDeGecmiseGirer() throws {
        let uzun = String(repeating: "uzun bir paragraf ", count: 20)
        let url = try sayfaKur("Not", metin: uzun)
        try SayfaGecmisi.hemenKaydet(metin: uzun, icerikURL: url, kok: kok)
        let dis = uzun + " dis"
        let kaydedici = NotKaydedici()
        kaydedici.sifirla(sonYazilan: uzun)
        kaydedici.degisiklikIsaretle()
        try dis.write(to: url, atomically: true, encoding: .utf8)

        let sonuc = SayfayiKaydet()(.init(metin: uzun + " bizim", url: url, mevcutURL: url, kaydedici: kaydedici))
        XCTAssertEqual(sonuc, .yazildiDisSurumGecmiste)
        XCTAssertTrue(gecmisMetinleri(url).contains(dis), "küçük dış değişiklik de geçmişe girmeli")
    }

    func testYedeklemeBasarisizsaDiskAyniKalir() throws {
        let url = try sayfaKur("Not", metin: "ilk\n")
        let kaydedici = NotKaydedici()
        kaydedici.sifirla(sonYazilan: "ilk\n")
        kaydedici.degisiklikIsaretle()
        try "disaridan\n".write(to: url, atomically: true, encoding: .utf8)
        var gecmiseEklenen = false
        let kaydet = SayfayiKaydet(gecmiseEkle: { _, _ in gecmiseEklenen = true },
                                   disSurumuYedekle: { _, _ in throw NSError(domain: "test", code: 1, userInfo: [NSLocalizedDescriptionKey: "yedek yok"]) })

        guard case .basarisiz(let neden) = kaydet(.init(metin: "bizim\n", url: url, mevcutURL: url, kaydedici: kaydedici)) else {
            return XCTFail("yedekleme başarısızsa kayıt başarısız olmalıydı")
        }
        XCTAssertTrue(neden.contains("yedek yok"))
        XCTAssertEqual(try oku(url), "disaridan\n")
        XCTAssertTrue(kaydedici.duzenlendiMi)
        XCTAssertFalse(gecmiseEklenen)
    }

    /// Yedekleme sırasında dosya yeniden değişirse tur yeniden denenir; ikisi de geçmişe girer.
    func testYarisBirTurSonraBasarir() throws {
        let url = try sayfaKur("Not", metin: "ilk\n")
        let kaydedici = NotKaydedici()
        kaydedici.sifirla(sonYazilan: "ilk\n")
        kaydedici.degisiklikIsaretle()
        try "dis0\n".write(to: url, atomically: true, encoding: .utf8)
        var sayac = 0
        let kaydet = SayfayiKaydet(disSurumuYedekle: { metin, hedef in
            try SayfaGecmisi.hemenKaydet(metin: metin, icerikURL: hedef, kok: self.kok)
            sayac += 1
            if sayac == 1 { try "dis1\n".write(to: hedef, atomically: true, encoding: .utf8) }
        })

        XCTAssertEqual(kaydet(.init(metin: "bizim\n", url: url, mevcutURL: url, kaydedici: kaydedici)),
                       .yazildiDisSurumGecmiste)
        XCTAssertEqual(try oku(url), "bizim\n")
        let metinler = gecmisMetinleri(url)
        XCTAssertTrue(metinler.contains("dis0\n") && metinler.contains("dis1\n"), "iki dış sürüm de geçmişte: \(metinler)")
    }

    /// Dosya her yedeklemede yine değişirse 3 tur sonra vazgeçilir; son dış sürüm diskte kalır.
    func testYarisUcTuraKadarSessizKayipVermez() throws {
        let url = try sayfaKur("Not", metin: "ilk\n")
        let kaydedici = NotKaydedici()
        kaydedici.sifirla(sonYazilan: "ilk\n")
        kaydedici.degisiklikIsaretle()
        try "dis0\n".write(to: url, atomically: true, encoding: .utf8)
        var sayac = 0
        let kaydet = SayfayiKaydet(disSurumuYedekle: { metin, hedef in
            try SayfaGecmisi.hemenKaydet(metin: metin, icerikURL: hedef, kok: self.kok)
            sayac += 1
            try "dis\(sayac)\n".write(to: hedef, atomically: true, encoding: .utf8)
        })

        guard case .basarisiz = kaydet(.init(metin: "bizim\n", url: url, mevcutURL: url, kaydedici: kaydedici)) else {
            return XCTFail("yarış sürerse kayıt başarısız olmalıydı")
        }
        XCTAssertEqual(sayac, 3)
        XCTAssertEqual(try oku(url), "dis3\n", "son dış sürüm ezilmemeli")
        XCTAssertTrue(kaydedici.duzenlendiMi)
        XCTAssertEqual(kaydedici.sonYazilanIcerik, "ilk\n")
    }
}
