import XCTest
import CGtk
import Foundation
import NotDefteriCekirdek
@testable import NotDefteriLinux

/// Son satırın altına tıklama: satır çoğaltmaz, yapıyı sürdürmez; Sol/Sağ sonrası yazılan
/// metin kutu/kod özniteliklerini ve paragraf boşluğunu devralmaz.
final class AltBosAlanaTiklamaTestleri: XCTestCase {
    private func olaylariIsle() {
        for _ in 0..<4 {
            GrafikTestOrtami.glibDongusu(0.002)
        }
    }

    private func bekle(_ kosul: () -> Bool) -> Bool {
        let son = Date().addingTimeInterval(3)
        repeat {
            olaylariIsle()
            if kosul() { return true }
        } while Date() < son
        return kosul()
    }

    private func kurulum(_ icerik: String) throws -> (editor: LinuxEditor, klasor: URL, temizle: () -> Void) {
        try XCTSkipUnless(GrafikTestOrtami.hazir, "GTK grafik ekranı yok.")
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NOTDEFTERI_KOK"]?.hasPrefix("/tmp/") == true,
                          "Bütünleşme testi sentetik NOTDEFTERI_KOK gerektirir.")
        let kimlik = "org.notdefteri.AltBosTiklama.t" + UUID().uuidString.replacingOccurrences(of: "-", with: "")
        let uygulama = try XCTUnwrap(gtk_application_new(kimlik, GApplicationFlags(rawValue: 1 << 5)))
        XCTAssertNotEqual(g_application_register(UnsafeMutableRawPointer(uygulama).assumingMemoryBound(to: GApplication.self), nil, nil), 0)
        let pencere = LinuxPencere(uygulama: uygulama)
        let editor = LinuxEditor(pencere: pencere)
        pencere.editor = editor
        LinuxBlokMenusu.kur(pencere: pencere, editor: editor)
        LinuxGorseller.kur(pencere: pencere, editor: editor)
        LinuxTablolar.kur(editor: editor)
        LinuxKodVeUyari.kur(pencere: pencere, editor: editor)
        LinuxKatlama.kur(pencere: pencere, editor: editor)
        let klasor = notlarKlasoru().appendingPathComponent("AltBosTiklama-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: klasor, withIntermediateDirectories: true)
        let url = klasor.appendingPathComponent("ilk.md")
        try icerik.write(to: url, atomically: true, encoding: .utf8)
        var acildi = false
        editor.notuAc(url) { acildi = $0 }
        XCTAssertTrue(bekle { acildi }, "Sentetik not açılamadı")
        gtk_window_set_default_size(nd_window(pencere.pencere), 640, 900)
        gtk_window_present(nd_window(pencere.pencere))
        XCTAssertTrue(bekle { gtk_widget_get_mapped(editor.metinGorunumu) != 0 })
        gtk_widget_grab_focus(editor.metinGorunumu)
        olaylariIsle()
        let temizle: () -> Void = {
            gtk_window_destroy(nd_window(pencere.pencere))
            g_object_unref(UnsafeMutableRawPointer(uygulama))
            try? FileManager.default.removeItem(at: klasor)
        }
        return (editor, klasor, temizle)
    }

    private func yukle(_ editor: LinuxEditor, _ icerik: String, klasor: URL) throws {
        let url = klasor.appendingPathComponent(UUID().uuidString + ".md")
        try icerik.write(to: url, atomically: true, encoding: .utf8)
        var acildi = false
        editor.notuAc(url, yenidenYukle: true) { acildi = $0 }
        XCTAssertTrue(bekle { acildi }, "Yeniden yükleme başarısız")
        XCTAssertTrue(bekle { editor.belge.string == markdowndenAttributedStringUret(icerik).string })
        olaylariIsle()
    }

    private func gorunum(_ editor: LinuxEditor) -> UnsafeMutablePointer<GtkTextView> {
        GtkKoprusu.gtkIsaretci(UnsafeMutableRawPointer(editor.metinGorunumu))
    }

    private func sonGorunurKonum(_ editor: LinuxEditor) -> Int {
        let ns = editor.belge.string as NSString
        var konum = ns.length - 1
        while konum > 0 {
            let c = ns.character(at: konum)
            if c != 0x0A && c != 0x0D && c != 0x20 && c != 0x09 && c != 0x200B { break }
            konum -= 1
        }
        return konum
    }

    /// Son görünür satırın altına tıklama; `kaydirma` satır tabanından aşağı kaydırır.
    private func altinaTikla(_ editor: LinuxEditor, kaydirma: Int32 = 15) -> Bool {
        let gorunum = gorunum(editor)
        var iter = LinuxMetinDonusumu.iter(editor.tampon, sonGorunurKonum(editor))
        var ust: Int32 = 0, boy: Int32 = 0
        gtk_text_view_get_line_yrange(gorunum, &iter, &ust, &boy)
        let islendi = editor.sonSatirinAltinaTiklandi(ust + boy + kaydirma)
        olaylariIsle()
        return islendi
    }

    private func solSag(_ editor: LinuxEditor) {
        let s = LinuxMetinDonusumu.secim(editor.tampon)
        LinuxMetinDonusumu.secimiAyarla(editor.tampon, NSRange(location: max(0, s.location - 1), length: 0))
        olaylariIsle()
        LinuxMetinDonusumu.secimiAyarla(editor.tampon, s)
        olaylariIsle()
    }

    private func yaz(_ editor: LinuxEditor, _ metin: String) {
        gtk_text_buffer_insert_interactive_at_cursor(editor.tampon, metin, -1, 1)
        olaylariIsle()
    }

    private func md(_ editor: LinuxEditor) -> String { markdownMetniUret(editor.belge) }

    private func yapiAnahtarlariVarMi(_ oznitelikler: [NSAttributedString.Key: Any]) -> Bool {
        let yapisal: [NSAttributedString.Key] = [
            kMetinBloguAnahtari, kUyariKutusuAnahtari, kParagrafGeometrisiAnahtari,
            kKodBloguAnahtari, kKodBloguDiliAnahtari, kBlokKimligiAnahtari
        ]
        return yapisal.contains { oznitelikler[$0] != nil }
    }

    private func satirY(_ editor: LinuxEditor, _ metin: String) -> (y: Int32, boy: Int32)? {
        let konum = (editor.belge.string as NSString).range(of: metin).location
        guard konum != NSNotFound else { return nil }
        let gorunum = gorunum(editor)
        var iter = LinuxMetinDonusumu.iter(editor.tampon, konum)
        var y: Int32 = 0, boy: Int32 = 0
        gtk_text_view_get_line_yrange(gorunum, &iter, &y, &boy)
        return (y, boy)
    }

    private func dogrula(_ editor: LinuxEditor, _ klasor: URL, ad: String, beklenen: String) throws {
        XCTAssertEqual(md(editor), beklenen, ad)
        let konum = (editor.belge.string as NSString).range(of: "abc").location
        XCTAssertNotEqual(konum, NSNotFound, ad)
        let attr = editor.belge.attributes(at: konum, effectiveRange: nil)
        XCTAssertFalse(yapiAnahtarlariVarMi(attr), "\(ad): yazılan metin yapı özniteliği devraldı")
        let tikY = try XCTUnwrap(satirY(editor, "abc"), ad)
        let yeni = md(editor)
        try yukle(editor, yeni, klasor: klasor)
        let yeniY = try XCTUnwrap(satirY(editor, "abc"), ad)
        XCTAssertLessThanOrEqual(abs(tikY.y - yeniY.y), 2, "\(ad): alt boşluk yeniden açılmış gibi değil")
        XCTAssertLessThanOrEqual(abs(tikY.boy - yeniY.boy), 2, "\(ad): satır yüksekliği değişti")
    }

    func testTumUyariRenkleriVeKodYonTuslariSonrasiDuzYazim() throws {
        let (editor, klasor, temizle) = try kurulum("# X\n\n> [!💡 sarı] \n")
        defer { temizle() }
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
            try yukle(editor, icerik, klasor: klasor)
            XCTAssertTrue(altinaTikla(editor), ad)
            solSag(editor)
            yaz(editor, "abc")
            try dogrula(editor, klasor, ad: ad, beklenen: beklenen)
        }
    }

    func testSatirSonuOlmayanYapilarDuzSatirAcar() throws {
        let (editor, klasor, temizle) = try kurulum("# X")
        defer { temizle() }
        var senaryolar: [(String, String, String)] = [
            ("baslik", "# X", "# X\nabc"),
            ("liste", "# X\n\n- madde", "# X\n\n- madde\nabc"),
            ("alinti", "# X\n\n> alinti", "# X\n\n> alinti\nabc"),
            ("kod", "# X\n\n```\nmetin\n```", "# X\n\n```\nmetin\n```\nabc")
        ]
        for renk in kUyariRenkTanimlari.map(\.ad) {
            senaryolar.append(("uyari-bos-\(renk)", "# X\n\n> [!💡 \(renk)] ",
                                "# X\n\n> [!💡 \(renk)] \nabc"))
            senaryolar.append(("uyari-dolu-\(renk)", "# X\n\n> [!💡 \(renk)] dolu",
                                "# X\n\n> [!💡 \(renk)] dolu\nabc"))
        }
        for (ad, icerik, beklenen) in senaryolar {
            try yukle(editor, icerik, klasor: klasor)
            XCTAssertTrue(altinaTikla(editor), ad)
            XCTAssertEqual(LinuxMetinDonusumu.secim(editor.tampon),
                           NSRange(location: editor.belge.length, length: 0), "\(ad): tıklama imleci belge sonunda değil")
            solSag(editor)
            yaz(editor, "abc")
            try dogrula(editor, klasor, ad: ad, beklenen: beklenen)
        }
    }
}
