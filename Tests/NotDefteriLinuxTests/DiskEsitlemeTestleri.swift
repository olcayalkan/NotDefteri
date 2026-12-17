import XCTest
import CGtk
import Foundation
import NotDefteriCekirdek
@testable import NotDefteriLinux

/// `diskleEsitle`: temizken dış sürümü yükler, imleci korur; düzenlemeyken dokunmaz.
final class DiskEsitlemeTestleri: XCTestCase {
    private func olaylariIsle() {
        for _ in 0..<3 {
            while g_main_context_iteration(nil, 0) != 0 {}
            RunLoop.current.run(until: Date().addingTimeInterval(0.001))
        }
    }

    private func kurulum(_ icerik: String) throws -> (editor: LinuxEditor, url: URL, temizle: () -> Void) {
        try XCTSkipUnless(GrafikTestOrtami.hazir, "GTK grafik ekranı yok.")
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NOTDEFTERI_KOK"]?.hasPrefix("/tmp/") == true,
                          "Bütünleşme testi sentetik NOTDEFTERI_KOK gerektirir.")
        let kimlik = "org.notdefteri.DiskEsitle.t" + UUID().uuidString.replacingOccurrences(of: "-", with: "")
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
        let klasor = notlarKlasoru().appendingPathComponent("DiskEsitle-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: klasor, withIntermediateDirectories: true)
        let url = klasor.appendingPathComponent("index.md")
        try icerik.write(to: url, atomically: true, encoding: .utf8)
        var acildi = false
        editor.notuAc(url) { acildi = $0 }
        olaylariIsle()
        XCTAssertTrue(acildi)
        gtk_window_present(nd_window(pencere.pencere))
        olaylariIsle()
        gtk_widget_grab_focus(editor.metinGorunumu)
        let temizle: () -> Void = {
            gtk_window_destroy(nd_window(pencere.pencere))
            g_object_unref(UnsafeMutableRawPointer(uygulama))
            try? FileManager.default.removeItem(at: klasor)
        }
        return (editor, url, temizle)
    }

    func testDiskleEsitleMetniYenilerImleciKorur() throws {
        let (editor, url, temizle) = try kurulum("Başlangıç son\n")
        defer { temizle() }
        LinuxMetinDonusumu.secimiAyarla(editor.tampon, NSRange(location: 5, length: 0))
        olaylariIsle()

        try "Dışarıdan gelen yeni metin\n".write(to: url, atomically: true, encoding: .utf8)
        editor.diskleEsitle()
        olaylariIsle()

        XCTAssertEqual(editor.belge.string, "Dışarıdan gelen yeni metin\n")
        XCTAssertEqual(LinuxMetinDonusumu.secim(editor.tampon).location, 5)
    }

    /// Eski belgenin geri alma adımları yeni metne uygulanırsa dış metin bozulur.
    func testYenidenYuklemeGeriAlmaGecmisiniSifirlar() throws {
        let (editor, url, temizle) = try kurulum("Başlangıç metni\n")
        defer { temizle() }
        editor.aralikDegistir(NSRange(location: 0, length: 0), ile: NSAttributedString(string: "bizim "))
        olaylariIsle()
        XCTAssertTrue(editor.simdiKaydet())
        try "Dışarıdan gelen yeni metin\n".write(to: url, atomically: true, encoding: .utf8)
        editor.diskleEsitle()
        olaylariIsle()

        XCTAssertNotNil(editor.geriAlYolu)
        editor.geriAlYolu?(false)
        olaylariIsle()
        XCTAssertEqual(editor.belge.string, "Dışarıdan gelen yeni metin\n")
    }

    func testImlecEmojiOrtasinaDuserseKayitKilitlenmez() throws {
        let (editor, url, temizle) = try kurulum("abcdefgh\n")
        defer { temizle() }
        LinuxMetinDonusumu.secimiAyarla(editor.tampon, NSRange(location: 5, length: 0))
        try "abcd😀fgh\n".write(to: url, atomically: true, encoding: .utf8)
        editor.diskleEsitle()
        olaylariIsle()

        XCTAssertNil(GtkKoprusu.aynalamaHatasi(editor.tampon))
        XCTAssertEqual(LinuxMetinDonusumu.secim(editor.tampon).location, 4)
    }

    func testDiskleEsitleDuzenlemeVarkenDokunmaz() throws {
        let (editor, url, temizle) = try kurulum("Başlangıç\n")
        defer { temizle() }
        let uzunluk = editor.belge.length
        editor.aralikDegistir(NSRange(location: uzunluk, length: 0), ile: NSAttributedString(string: " bizim"))
        XCTAssertTrue(editor.kaydedilmemisDegisiklikVar)

        try "dışarıdan\n".write(to: url, atomically: true, encoding: .utf8)
        editor.diskleEsitle()

        // Eşzamanlı denetim: kaydedilmemiş değişiklik varken tampon ve disk dokunulmaz.
        XCTAssertTrue(editor.belge.string.contains("bizim"))
        XCTAssertFalse(editor.belge.string.contains("dışarıdan"))
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "dışarıdan\n")
    }
}
