import XCTest
import AppKit
@testable import NotDefteriCekirdek
@testable import NotDefteriMac

/// Son satırın altındaki boş alana tıklama: yazı hemen metnin altında başlamalı,
/// kutunun/başlığın içinde kalmamalı, araya boş satır girmemeli.
final class AltBosAlanaTiklamaTestleri: XCTestCase {
    private func editor(_ md: String) -> NotMetinGorunumu {
        _ = NSApplication.shared
        let e = NotMetinGorunumu(frame: NSRect(x: 0, y: 0, width: 600, height: 800))
        e.isRichText = true; e.isEditable = true; e.allowsUndo = true
        e.typingAttributes = [.font: varsayilanFont(), .foregroundColor: kMetinRenk]
        e.textStorage?.delegate = e
        e.textStorage?.setAttributedString(MacBelgeAdaptoru.markdownuAc(md))
        e.layoutManager?.ensureLayout(for: e.textContainer!)
        return e
    }

    private func md(_ e: NotMetinGorunumu) -> String { markdownMetniUret(e.textStorage!) }

    /// Alt boş alana tıklar; `kaydirma` usedRect tabanından yukarı/aşağı kaydırır.
    private func altinaTikla(_ e: NotMetinGorunumu, kaydirma: CGFloat = 15) -> Bool {
        let kullanilan = e.layoutManager!.usedRect(for: e.textContainer!)
        let nokta = NSPoint(x: 20, y: e.textContainerOrigin.y + kullanilan.maxY + kaydirma)
        return e.sonSatirinAltinaTiklandi(nokta)
    }

    private func yaz(_ e: NotMetinGorunumu, _ metin: String) {
        e.insertText(metin, replacementRange: e.selectedRange())
    }

    /// Kod bloğunun sonunda boş satır varken oraya tıklamak kodu sürdürmemeli.
    func testKodBlogununSonundakiBosSatirdaTiklamaKutudanCikar() {
        let e = editor("# X\n\n```\nmetin\n\n```\n")
        XCTAssertTrue(altinaTikla(e, kaydirma: -8))
        yaz(e, "dis")
        XCTAssertEqual(md(e), "# X\n\n```\nmetin\n\n```\ndis")
    }

    /// Kutunun altında hazır boş satır varsa yazı oraya, boşluksuz başlar.
    func testKodBlogununAltindakiBosSatiriKullanir() {
        let e = editor("# X\n\n```\nmetin\n```\n\n")
        XCTAssertTrue(altinaTikla(e))
        yaz(e, "dis")
        XCTAssertEqual(md(e), "# X\n\n```\nmetin\n```\ndis\n")
    }

    /// Başlık satırının altına tıklayınca yazı hemen altında ve başlık biçiminde olmadan başlar.
    func testBaslikAltinaTiklamaDuzSatirAcar() {
        let e = editor("# X\n\n## baslik\n")
        XCTAssertTrue(altinaTikla(e))
        yaz(e, "govde")
        XCTAssertEqual(md(e), "# X\n\n## baslik\ngovde")
        let konum = (e.string as NSString).range(of: "govde").location
        XCTAssertNil(e.textStorage!.attribute(kBaslikSeviyesiAnahtari, at: konum, effectiveRange: nil))
    }

    /// Listenin altına tıklayınca yazı yeni maddeye dönüşmeden düz satır olarak başlar.
    func testListeAltinaTiklamaDuzSatirAcar() {
        let e = editor("# X\n\n- madde\n")
        XCTAssertTrue(altinaTikla(e))
        yaz(e, "yeni")
        XCTAssertEqual(md(e), "# X\n\n- madde\nyeni")
    }

    /// Satır sonu zaten varsa tıklama satır çoğaltmamalı (tek tık = 2 boş satır şikâyeti).
    func testTiklamaSatirCogaltmaz() {
        let e = editor("# X\n\n```\nmetin\n```\n")
        let once = e.textStorage!.length
        XCTAssertTrue(altinaTikla(e))
        XCTAssertEqual(e.textStorage!.length, once)
    }

    /// Düz metnin sonunda satır sonu yoksa yeni satır açılır.
    func testSatirSonuYoksaYeniSatirAcar() {
        let e = editor("abc")
        XCTAssertTrue(altinaTikla(e))
        XCTAssertEqual(md(e), "abc\n")
    }

    private func yapiAnahtarlariVarMi(_ oznitelikler: [NSAttributedString.Key: Any]) -> Bool {
        let yapisal: [NSAttributedString.Key] = [
            kMetinBloguAnahtari, kUyariKutusuAnahtari, kParagrafGeometrisiAnahtari,
            kKodBloguAnahtari, kKodBloguDiliAnahtari, kBlokKimligiAnahtari
        ]
        return yapisal.contains { oznitelikler[$0] != nil }
    }

    private func yukseklik(_ e: NotMetinGorunumu) -> CGFloat {
        let yerlesim = e.layoutManager!, kap = e.textContainer!
        yerlesim.ensureLayout(for: kap)
        return yerlesim.usedRect(for: kap).height
    }

    /// Tıklama → Sol → Sağ → yazma sonrası yazı düz paragraf olmalı; kutu/kod çerçevesi ve
    /// paragraf boşluğu yeni satıra taşınmamalı. Kod bloğu ve tüm uyarı renkleri aynı kuraldır.
    func testTumUyariRenkleriVeKodYonTuslariSonrasiDuzYazim() {
        var senaryolar: [(String, String, String)] = [
            ("kod", "# X\n\n```\nmetin\n```\n", "# X\n\n```\nmetin\n```\nabc"),
            ("kod-bos-satir", "# X\n\n```\nmetin\n```\n\n", "# X\n\n```\nmetin\n```\nabc\n")
        ]
        for renk in kUyariRenkTanimlari.map(\.ad) {
            senaryolar.append(("uyari-bos-\(renk)", "# X\n\n> [!💡 \(renk)] \n",
                                "# X\n\n> [!💡 \(renk)] \nabc"))
            senaryolar.append(("uyari-dolu-\(renk)", "# X\n\n> [!💡 \(renk)] dolu\n",
                                "# X\n\n> [!💡 \(renk)] dolu\nabc"))
            senaryolar.append(("uyari-bosluk-\(renk)", "# X\n\n> [!💡 \(renk)] dolu\n\n",
                                "# X\n\n> [!💡 \(renk)] dolu\nabc\n"))
        }
        for (ad, icerik, beklenen) in senaryolar {
            let e = editor(icerik)
            XCTAssertTrue(altinaTikla(e), ad)
            e.moveLeft(nil)
            e.moveRight(nil)
            XCTAssertFalse(yapiAnahtarlariVarMi(e.typingAttributes), "\(ad): yazım kutu özniteliği taşıyor")
            yaz(e, "abc")
            XCTAssertEqual(md(e), beklenen, ad)
            let konum = (e.string as NSString).range(of: "abc").location
            let attr = e.textStorage!.attributes(at: konum, effectiveRange: nil)
            XCTAssertFalse(yapiAnahtarlariVarMi(attr), "\(ad): yazılan metin kutu özniteliği devraldı")
            let stil = attr[.paragraphStyle] as? NSParagraphStyle
            XCTAssertEqual(stil?.paragraphSpacingBefore ?? 0, 0, ad)
            XCTAssertEqual(stil?.paragraphSpacing ?? 0, 0, ad)
            XCTAssertEqual(yukseklik(e), yukseklik(editor(md(e))), accuracy: 1.5, "\(ad): alt boşluk fazla")
        }
    }

    /// Satır sonu olmayan dosyalarda listenin/alıntının/başlığın/kutunun altına tıklamak
    /// yapıyı sürdürmez; hemen altında düz paragraf açar.
    func testSatirSonuOlmayanYapilarDuzSatirAcar() {
        var senaryolar: [(String, String, String)] = [
            ("baslik", "# X", "# X\nabc"),
            ("liste", "# X\n\n- madde", "# X\n\n- madde\nabc"),
            ("alinti", "# X\n\n> alinti", "# X\n\n> alinti\nabc"),
            ("kod", "# X\n\n```\nmetin\n```", "# X\n\n```\nmetin\n```\nabc"),
            ("kod-ve-satir", "# Cross-Site Scripting XSS\n\n```\nİstemci tarafında kod enjekte etme\n```\naaa",
             "# Cross-Site Scripting XSS\n\n```\nİstemci tarafında kod enjekte etme\n```\naaa\nabc")
        ]
        for renk in kUyariRenkTanimlari.map(\.ad) {
            senaryolar.append(("uyari-bos-\(renk)", "# X\n\n> [!💡 \(renk)] ",
                                "# X\n\n> [!💡 \(renk)] \nabc"))
            senaryolar.append(("uyari-dolu-\(renk)", "# X\n\n> [!💡 \(renk)] dolu",
                                "# X\n\n> [!💡 \(renk)] dolu\nabc"))
        }
        for (ad, icerik, beklenen) in senaryolar {
            let e = editor(icerik)
            XCTAssertTrue(altinaTikla(e), ad)
            XCTAssertEqual(e.selectedRange(), NSRange(location: e.textStorage!.length, length: 0), "\(ad): tıklama imleci belge sonunda değil")
            e.moveLeft(nil)
            e.moveRight(nil)
            yaz(e, "abc")
            XCTAssertEqual(md(e), beklenen, ad)
            XCTAssertEqual(e.selectedRange(), NSRange(location: e.textStorage!.length, length: 0), "\(ad): yazım imleci belge sonunda değil")
            let konum = (e.string as NSString).range(of: "abc").location
            let attr = e.textStorage!.attributes(at: konum, effectiveRange: nil)
            XCTAssertFalse(yapiAnahtarlariVarMi(attr), "\(ad): yazılan metin yapı özniteliği devraldı")
            XCTAssertEqual(yukseklik(e), yukseklik(editor(md(e))), accuracy: 1.5, "\(ad): alt boşluk fazla")
        }
    }

    /// Belge sonundaki ekstra satır yeni boş paragraftır; bir önceki paragrafın kutu üst
    /// boşluğunu devralırsa imleç yazının bir satır altında durup ilk tuşta sıçrıyordu.
    func testBelgeSonuEkstraSatiriKutuBoslugunuDevralmaz() {
        for icerik in ["# X\n\n```\nmetin\n```\n", "# X\n\n> [!💡 Not] dolu\n", "# X\n\n## baslik\n"] {
            let e = editor(icerik)
            let yerlesim = e.layoutManager!
            yerlesim.ensureLayout(for: e.textContainer!)
            XCTAssertEqual(e.layoutManager(yerlesim, paragraphSpacingBeforeGlyphAt: yerlesim.numberOfGlyphs,
                                           withProposedLineFragmentRect: NSRect(x: 0, y: 40, width: 600, height: 17)),
                           0, icerik)
            let ekstra = yerlesim.extraLineFragmentRect
            XCTAssertEqual(yerlesim.extraLineFragmentUsedRect.minY, ekstra.minY, icerik)
        }
    }

    /// Normal kutu satırı üst boşluğunu korur; düzeltme yalnızca ekstra satırı kapsar.
    func testKutuSatiriUstBoslugunuKorur() {
        let e = editor("# X\n\n```\nmetin\n```\n")
        let yerlesim = e.layoutManager!
        let glif = yerlesim.glyphIndexForCharacter(at: (e.string as NSString).range(of: "metin").location)
        XCTAssertEqual(e.layoutManager(yerlesim, paragraphSpacingBeforeGlyphAt: glif,
                                       withProposedLineFragmentRect: NSRect(x: 0, y: 40, width: 600, height: 17)),
                       10)
    }
}
