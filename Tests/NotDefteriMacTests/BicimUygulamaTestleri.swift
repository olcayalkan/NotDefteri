import XCTest
import AppKit
@testable import NotDefteriCekirdek
@testable import NotDefteriMac

final class BicimUygulamaTestleri: XCTestCase {
    private var kok: URL!
    private var oncekiKok: String?

    override func setUp() {
        super.setUp()
        _ = NSApplication.shared
        kok = FileManager.default.temporaryDirectory.appendingPathComponent("bicim-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: kok, withIntermediateDirectories: true)
        oncekiKok = ProcessInfo.processInfo.environment["NOTDEFTERI_KOK"]
        setenv("NOTDEFTERI_KOK", kok.path, 1)
    }

    override func tearDown() {
        for pencere in NotPenceresi.icerikPencereleri { pencere.close() }
        if let oncekiKok { setenv("NOTDEFTERI_KOK", oncekiKok, 1) } else { unsetenv("NOTDEFTERI_KOK") }
        try? FileManager.default.removeItem(at: kok)
        super.tearDown()
    }

    private func pencereAc(_ icerik: String) throws -> NotPenceresi {
        let url = kok.appendingPathComponent("Sayfa").appendingPathComponent(kIcerikDosyaAdi)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try icerik.write(to: url, atomically: true, encoding: .utf8)
        return NotPenceresi.icerikPenceresiAc(url, yanindaki: nil)
    }

    func testSeciliMetneKalinVeItalikUygulanir() throws {
        let pencere = try pencereAc("bir iki")
        let editor = pencere.metinGorunumu
        let aralik = (editor.string as NSString).range(of: "iki")
        editor.setSelectedRange(aralik)
        pencere.kalinKomutu(nil)
        pencere.italikKomutu(nil)
        let o = editor.textStorage!.attributes(at: aralik.location + 1, effectiveRange: nil)
        XCTAssertEqual(o[kKalinAnahtari] as? Bool, true)
        XCTAssertEqual(o[kItalikAnahtari] as? Bool, true)
        XCTAssertTrue(editor.belgeAdaptoru.kalinMi(o))
        let font = try XCTUnwrap(o[.font] as? NSFont)
        XCTAssertTrue(italikMi(font))
        XCTAssertEqual(markdownMetniUret(editor.textStorage!), "bir ***iki***")
    }

    func testKalinKapatilirVeGeriAlinir() throws {
        let pencere = try pencereAc("bir iki")
        let editor = pencere.metinGorunumu
        let aralik = (editor.string as NSString).range(of: "iki")
        editor.setSelectedRange(aralik)
        pencere.kalinKomutu(nil)
        XCTAssertEqual(markdownMetniUret(editor.textStorage!), "bir **iki**")
        pencere.geriAlKomutu(nil)
        XCTAssertEqual(markdownMetniUret(editor.textStorage!), "bir iki")
        pencere.ileriAlKomutu(nil)
        XCTAssertEqual(markdownMetniUret(editor.textStorage!), "bir **iki**")
    }

    func testSecimYoksaSonrakiYazimKalinlasir() throws {
        let pencere = try pencereAc("bir ")
        let editor = pencere.metinGorunumu
        editor.setSelectedRange(NSRange(location: 4, length: 0))
        pencere.kalinKomutu(nil)
        XCTAssertEqual(editor.typingAttributes[kKalinAnahtari] as? Bool, true)
        editor.insertText("iki", replacementRange: NSRange(location: NSNotFound, length: 0))
        let o = editor.textStorage!.attributes(at: 5, effectiveRange: nil)
        XCTAssertEqual(o[kKalinAnahtari] as? Bool, true, "yazılan metin kalın olmadı")
        XCTAssertEqual(markdownMetniUret(editor.textStorage!), "bir **iki**")
    }

    /// Yüzen çubuğun düğmesine basılıyken `didChangeText()` paneli kaldırırsa
    /// tıklama yarım kalır; ikinci basış ve geri alma çalışmaz. Biçim komutu
    /// sürerken çubuk korunmalı, normal yazımda ise gizlenmelidir.
    func testBiCubuguKomutuSirasindaCubukPaneliKorunur() throws {
        let pencere = try pencereAc("bir iki")
        let editor = pencere.metinGorunumu
        let aralik = (editor.string as NSString).range(of: "iki")
        editor.setSelectedRange(aralik)
        editor.secimCubugu.goster(NSRect(x: 0, y: 0, width: 10, height: 10), pencere: pencere)
        XCTAssertNotNil(editor.secimCubugu.window, "Başlangıçta çubuk paneli ekli değil")

        editor.bicimCubuguKomutuUygulaniyor = true
        editor.didChangeText()
        XCTAssertNotNil(editor.secimCubugu.window, "Biçim komutu sırasında çubuk kaldırıldı")

        editor.bicimCubuguKomutuUygulaniyor = false
        editor.didChangeText()
        XCTAssertNil(editor.secimCubugu.window, "Normal yazımda çubuk gizlenmedi")
    }
}
