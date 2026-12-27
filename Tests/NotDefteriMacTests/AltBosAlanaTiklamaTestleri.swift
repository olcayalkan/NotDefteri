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

    /// Gerçek pencere düzenindeki metin görünümü: kap genişliği görünümden dar olan sağ boşluk
    /// ve satırın altındaki boş alan tıklamayı metin görünümüne ulaştırmalı.
    private func pencereliEditor(_ md: String) -> (pencere: NSWindow, editor: NotMetinGorunumu) {
        _ = NSApplication.shared
        let pencere = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 680, height: 520),
                               styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        let icerik = pencere.contentView!
        let kaydirma = NSScrollView(frame: NSRect(x: 190, y: 22, width: 490, height: 436))
        kaydirma.hasVerticalScroller = true
        kaydirma.kagitKaydiriciKullan()
        kaydirma.hasHorizontalScroller = false
        kaydirma.drawsBackground = false
        kaydirma.borderType = .noBorder

        let e = NotMetinGorunumu(frame: NSRect(origin: .zero, size: kaydirma.contentSize))
        e.autoresizingMask = [.width]
        e.minSize = NSSize(width: 0, height: kaydirma.contentSize.height)
        e.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        e.isRichText = true
        e.isEditable = true
        e.allowsUndo = true
        e.font = varsayilanFont()
        e.textColor = kMetinRenk
        e.backgroundColor = aktifTema.arkaplan
        e.insertionPointColor = kMetinRenk
        e.isVerticallyResizable = true
        e.isHorizontallyResizable = false
        e.textContainer?.widthTracksTextView = false
        e.textContainer?.heightTracksTextView = false
        e.typingAttributes = [.font: varsayilanFont(), .foregroundColor: kMetinRenk]
        e.textStorage?.delegate = e
        kaydirma.documentView = e
        icerik.addSubview(kaydirma)
        pencere.layoutIfNeeded()

        let genislik = kaydirma.contentView.bounds.width
        let kapGenisligi = min(1200, max(1, genislik - 48))
        e.textContainerInset = NSSize(width: max(0, (genislik - kapGenisligi) / 2), height: 4)
        e.textContainer?.size = NSSize(width: kapGenisligi, height: .greatestFiniteMagnitude)
        e.frame = NSRect(origin: .zero, size: kaydirma.contentSize)
        e.textStorage?.setAttributedString(MacBelgeAdaptoru.markdownuAc(md))
        e.layoutManager?.ensureLayout(for: e.textContainer!)
        return (pencere, e)
    }

    private func sonGorunurSatirKaresi(_ e: NotMetinGorunumu) -> NSRect {
        let ns = e.string as NSString
        var konum = ns.length - 1
        while konum > 0 {
            let c = ns.character(at: konum)
            if c != 0x0A && c != 0x0D && c != 0x20 && c != 0x09 && c != 0x200B { break }
            konum -= 1
        }
        let duzen = e.layoutManager!
        let glif = duzen.glyphIndexForCharacter(at: konum)
        var satir = duzen.lineFragmentRect(forGlyphAt: glif, effectiveRange: nil)
        satir.origin.y += e.textContainerOrigin.y
        return satir
    }

    /// Sonu çok satırlı ya da son kod bloğu olan notta kod satırının sağ boşluğuna ve kutu
    /// altındaki boş alana tıklama clip view'a değil metin görünümüne ulaşmalı.
    func testSonKodBlogundaSagveAltBoslukTiklamasiMetinGorunumuneUlasir() {
        let notlar = [
            "# X\n\n```swift\nlet a = 1\nlet b = 2\n```\n",
            "# X\n\n```\nilk\n```\n\n```python\nprint(1)\nprint(2)\n```\n\n"
        ]
        for md in notlar {
            let (pencere, e) = pencereliEditor(md)
            let satir = sonGorunurSatirKaresi(e)
            let sagX = e.bounds.maxX - 5
            let altY = satir.maxY + 12
            let noktalar = [
                NSPoint(x: sagX, y: satir.midY),
                NSPoint(x: sagX, y: altY),
                NSPoint(x: min(200, e.bounds.maxX - 60), y: altY)
            ]
            for nokta in noktalar {
                let pencereNoktasi = e.convert(nokta, to: nil)
                let isabet = pencere.contentView?.hitTest(pencereNoktasi)
                XCTAssertTrue(isabet === e, "\(md) nokta=\(nokta) isabet=\(String(describing: isabet))")
            }
            let kodSonu = (e.string as NSString).range(of: "print(2)").location == NSNotFound
                ? "let b = 2" : "print(2)"
            let beklenen = NSMaxRange((e.string as NSString).range(of: kodSonu))
            XCTAssertEqual(e.characterIndexForInsertion(at: NSPoint(x: sagX, y: satir.midY)), beklenen)
        }
    }

    /// Sonu kod bloğu ve birden çok boş satırla biten notta her boş satıra tıklama kendi
    /// satırına imleç koymalı; hepsi ilk boş satıra kaymamalı.
    func testKodBloguSonrasiBosSatirlaraTekTekTiklanabilir() throws {
        let (pencere, e) = pencereliEditor("# X\n\n```\nRCE \n```\n\n\n\n")
        let ns = e.string as NSString
        let yerlesim = e.layoutManager!
        var bosSatirlar: [Int] = []
        var konum = ns.length - 1
        while konum > 0, ns.character(at: konum) == 0x0A,
              e.textStorage!.attribute(kKodBloguAnahtari, at: konum, effectiveRange: nil) == nil {
            bosSatirlar.append(konum)
            konum -= 1
        }
        bosSatirlar.reverse()
        XCTAssertEqual(bosSatirlar.count, 3, "not kod bloğundan sonra üç boş satırla biter")
        for bos in bosSatirlar {
            let glif = yerlesim.glyphIndexForCharacter(at: bos)
            var satir = yerlesim.lineFragmentRect(forGlyphAt: glif, effectiveRange: nil)
            satir.origin.y += e.textContainerOrigin.y
            let nokta = NSPoint(x: 120, y: satir.midY)
            let bas = try XCTUnwrap(NSEvent.mouseEvent(
                with: .leftMouseDown, location: e.convert(nokta, to: nil), modifierFlags: [], timestamp: 0,
                windowNumber: pencere.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1))
            let birak = try XCTUnwrap(NSEvent.mouseEvent(
                with: .leftMouseUp, location: e.convert(nokta, to: nil), modifierFlags: [], timestamp: 0.01,
                windowNumber: pencere.windowNumber, context: nil, eventNumber: 2, clickCount: 1, pressure: 0))
            e.setSelectedRange(NSRange(location: 0, length: 0))
            NSApp.postEvent(birak, atStart: false)
            e.mouseDown(with: bas)
            XCTAssertEqual(e.selectedRange(), NSRange(location: bos, length: 0),
                           "boş satır \(bos) tıklanan satıra konmalı")
            e.insertText("Z", replacementRange: NSRange(location: NSNotFound, length: 0))
            XCTAssertEqual((e.string as NSString).range(of: "Z").location, bos,
                           "yazı tıklanan boş satıra yazılmalı")
            e.undoManager?.undo()
        }
    }

    /// Son kod bloğunun altına tıklayıp bloğu tamamen seçerek silince boş kod bloğu kalmamalı.
    func testSonKodBlogununAltinaTiklayipTamBlokSilinceBosKutuKalmaz() {
        let e = editor("# X\n\n```\nRCE \n```\n")
        XCTAssertTrue(altinaTikla(e))
        let tumu = NSRange(location: 0, length: e.textStorage!.length)
        let blok = e.cerceveliBlokAraliklari(tumu, anahtar: kKodBloguAnahtari)[0]
        XCTAssertEqual(e.selectedRange(), NSRange(location: e.textStorage!.length, length: 0))
        e.moveUpAndModifySelection(nil)
        XCTAssertEqual(e.selectedRange(), blok)
        e.deleteBackward(nil)
        XCTAssertEqual(md(e), "# X\n\n")
        XCTAssertTrue(e.cerceveliBlokAraliklari(NSRange(location: 0, length: e.textStorage!.length),
                                                anahtar: kKodBloguAnahtari).isEmpty)
        var kodVar = false
        e.textStorage!.enumerateAttribute(kKodBloguAnahtari, in: NSRange(location: 0, length: e.textStorage!.length)) {
            deger, _, _ in if deger != nil { kodVar = true }
        }
        XCTAssertFalse(kodVar, "silinen kod bloğunun öznitelikleri kalmamalı")
    }

    /// Son kod bloğunun altındaki boş alana tıklayınca metin görünümü ilk yanıtlayıcı olur,
    /// imleç belgenin sonuna konur; klavye odağı başka alanda kalmaz.
    func testSonKodBloguAltinaTiklamaIlkYanitlayiciYapar() {
        let (pencere, e) = pencereliEditor("# X\n\n```\nlet a = 1\nlet b = 2\n```\n")
        let odak = OdakAlani(frame: NSRect(x: 10, y: 10, width: 10, height: 10))
        pencere.contentView?.addSubview(odak)
        XCTAssertTrue(pencere.makeFirstResponder(odak))
        let satir = sonGorunurSatirKaresi(e)
        XCTAssertTrue(e.sonSatirinAltinaTiklandi(NSPoint(x: 150, y: satir.maxY + 12)))
        XCTAssertTrue(pencere.firstResponder === e)
        XCTAssertEqual(e.selectedRange(),
                       NSRange(location: sonSatirAltinaTiklamaHedefi(e.textStorage!), length: 0))
    }
}

private final class OdakAlani: NSView {
    override var acceptsFirstResponder: Bool { true }
}
