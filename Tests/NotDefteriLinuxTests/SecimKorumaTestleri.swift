import XCTest
import CGtk
import Foundation
import NotDefteriCekirdek
@testable import NotDefteriLinux

/// `notify::has-selection` bildirimlerini saymak için kutu (closure yakalaması gerekir).
private final class SecimBildirimSayaci {
    var sayi = 0
}

/// #24: Satır içi biçim değişikliği seçili metni silip yeniden eklememeli; seçim hiç boşalmamalı.
/// Sil/ekle bir anlık boşluk bırakır ve PRIMARY yarışı seçimi kalıcı silebilir.
final class SecimKorumaTestleri: XCTestCase {
    private func olaylariIsle() {
        for _ in 0..<3 {
            while g_main_context_iteration(nil, 0) != 0 {}
            RunLoop.current.run(until: Date().addingTimeInterval(0.001))
        }
    }

    /// Pencere/editör kurulumu UstUsteKullanimTestleri ile aynı; temizlik kapatma closure'ıyla döner.
    private func kurulum() throws -> (editor: LinuxEditor, temizle: () -> Void) {
        try XCTSkipUnless(GrafikTestOrtami.hazir, "GTK grafik ekranı yok.")
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NOTDEFTERI_KOK"]?.hasPrefix("/tmp/") == true,
                          "Bütünleşme testi sentetik NOTDEFTERI_KOK gerektirir.")
        // Aynı süreçte iki test aynı kimliği D-Bus'a ikinci kez kaydedemez; kimlik her kurulumda tekildir.
        let kimlik = "org.notdefteri.SecimKoruma.t" + UUID().uuidString.replacingOccurrences(of: "-", with: "")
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
        let klasor = notlarKlasoru().appendingPathComponent("SecimKoruma-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: klasor, withIntermediateDirectories: true)
        let url = klasor.appendingPathComponent("index.md")
        try "Başlangıç 😀 İstanbul son".write(to: url, atomically: true, encoding: .utf8)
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
        return (editor, temizle)
    }

    private func seciliAralik(_ editor: LinuxEditor) throws -> (metin: String, aralik: NSRange) {
        let metin = editor.belge.string
        let aralik = (metin as NSString).range(of: "😀 İstanbul")
        XCTAssertNotEqual(aralik.location, NSNotFound, "Seçilecek metin bulunamadı: \(metin)")
        return (metin, aralik)
    }

    private func puntoOrani(_ editor: LinuxEditor, _ aralik: NSRange) -> Double? {
        editor.belge.attribute(kPuntoOlcegiAnahtari, at: aralik.location, effectiveRange: nil) as? Double
    }

    func testPuntoDegistirSecimiBosaltmaz() throws {
        let (editor, temizle) = try kurulum()
        defer { temizle() }
        let (ilkMetin, aralik) = try seciliAralik(editor)
        guard aralik.location != NSNotFound else { return }
        let sayac = SecimBildirimSayaci()
        GtkKoprusu.sinyalBagla(UnsafeMutableRawPointer(editor.tampon), "notify::has-selection") { (_: gpointer?) in
            sayac.sayi += 1
        }
        LinuxMetinDonusumu.secimiAyarla(editor.tampon, aralik)
        olaylariIsle()
        XCTAssertEqual(LinuxMetinDonusumu.secim(editor.tampon), aralik)
        sayac.sayi = 0

        editor.puntoDegistir(fark: 1)
        editor.puntoDegistir(fark: 1)
        olaylariIsle()
        XCTAssertEqual(sayac.sayi, 0, "notify::has-selection geldi; seçim bir an bile boşalmamalıydı.")
        XCTAssertEqual(LinuxMetinDonusumu.secim(editor.tampon), aralik)
        XCTAssertEqual(try XCTUnwrap(puntoOrani(editor, aralik)), 16.0 / 14.0, accuracy: 0.000001)
        XCTAssertEqual(editor.belge.string, ilkMetin)

        editor.puntoDegistir(fark: -1)
        editor.puntoDegistir(fark: -1)
        olaylariIsle()
        XCTAssertEqual(sayac.sayi, 0, "notify::has-selection geldi; seçim bir an bile boşalmamalıydı.")
        XCTAssertEqual(LinuxMetinDonusumu.secim(editor.tampon), aralik)
        XCTAssertNil(puntoOrani(editor, aralik))
        XCTAssertEqual(editor.belge.string, ilkMetin)
    }

    func testPuntoDegistirGeriAlmaBaslangicaDoner() throws {
        let (editor, temizle) = try kurulum()
        defer { temizle() }
        let (ilkMetin, aralik) = try seciliAralik(editor)
        guard aralik.location != NSNotFound else { return }
        LinuxMetinDonusumu.secimiAyarla(editor.tampon, aralik)
        olaylariIsle()
        XCTAssertNil(puntoOrani(editor, aralik))

        editor.puntoDegistir(fark: 1)
        olaylariIsle()
        XCTAssertEqual(try XCTUnwrap(puntoOrani(editor, aralik)), 15.0 / 14.0, accuracy: 0.000001)

        editor.geriAlIstendi(ileri: false)
        olaylariIsle()
        XCTAssertNil(puntoOrani(editor, aralik))
        XCTAssertEqual(editor.belge.string, ilkMetin)
    }
}
