import XCTest
import CGtk
import Foundation
import Glibc
@testable import NotDefteriLinux

/// #87: yanıt işleyicisi ana iş parçacığını saniyelerce tutabilir (büyük dosya yükleme). Kapanan diyalog
/// o sırada ekranda ve odakta kalırsa basılan tuşlar ona gider ve kaybolur.
final class DiyalogKapanmaTestleri: XCTestCase {
    /// Odağı uygulamanınkinden ayrı bir X bağlantısıyla okur; pencere yöneticisi ve klavye de böyle görür.
    private final class XGozcusu {
        private typealias Ac = @convention(c) (UnsafePointer<CChar>?) -> OpaquePointer?
        private typealias Kapat = @convention(c) (OpaquePointer) -> Int32
        private typealias Odak = @convention(c) (OpaquePointer, UnsafeMutablePointer<UInt>, UnsafeMutablePointer<Int32>) -> Int32
        private let ekran: OpaquePointer, kapat: Kapat, odakOku: Odak

        /// libX11, GTK ile zaten yüklüdür; ayrıca bağlanmaz.
        init?() {
            guard let ac = Glibc.dlsym(nil, "XOpenDisplay"), let kapat = Glibc.dlsym(nil, "XCloseDisplay"),
                  let odak = Glibc.dlsym(nil, "XGetInputFocus"),
                  let ekran = unsafeBitCast(ac, to: Ac.self)(nil) else { return nil }
            self.ekran = ekran
            self.kapat = unsafeBitCast(kapat, to: Kapat.self)
            odakOku = unsafeBitCast(odak, to: Odak.self)
        }

        deinit { _ = kapat(ekran) }

        var odak: UInt {
            var pencere: UInt = 0, donus: Int32 = 0
            _ = odakOku(ekran, &pencere, &donus)
            return pencere
        }
    }

    /// Ana döngüyü işletmeden bekler: yanıt işleyicisi meşgulken olan durumun aynısı.
    private func dongusuzBekle(_ kosul: () -> Bool) -> Bool {
        let son = Date().addingTimeInterval(2)
        while !kosul() {
            if Date() > son { return false }
            usleep(10_000)
        }
        return true
    }

    private func donguyleBekle(_ kosul: () -> Bool) -> Bool {
        let son = Date().addingTimeInterval(5)
        while !kosul() {
            if Date() > son { return false }
            while g_main_context_iteration(nil, 0) != 0 {}
            RunLoop.current.run(until: Date().addingTimeInterval(0.005))
        }
        return true
    }

    func testYanitIslenirkenDiyalogEkrandaVeOdaktaKalmaz() throws {
        try XCTSkipUnless(GrafikTestOrtami.hazir, "GTK grafik ekranı yok.")
        let ekranTuru = String(cString: g_type_name_from_instance(
            UnsafeMutableRawPointer(try XCTUnwrap(gdk_display_get_default())).assumingMemoryBound(to: GTypeInstance.self)))
        try XCTSkipUnless(ekranTuru == "GdkX11Display", "Odak yalnız X11'de dışarıdan okunabilir.")
        let gozcu = try XCTUnwrap(XGozcusu())

        let ust = try XCTUnwrap(gtk_window_new())
        defer { gtk_window_destroy(nd_window(ust)) }
        gtk_window_present(nd_window(ust))

        var yanit: Int?, odaktanCikti = false, diyalogKimligi: UInt = 0
        LinuxDiyalog.mesaj(ust: ust, baslik: "Deneme", aciklama: "", dugmeler: ["İptal", "Devam"]) { secilen in
            odaktanCikti = self.dongusuzBekle { gozcu.odak != diyalogKimligi }
            yanit = secilen
        }
        let pencereler = try XCTUnwrap(gtk_window_get_toplevels())
        var diyalog: UnsafeMutablePointer<GtkWindow>?
        for sira in 0..<g_list_model_get_n_items(pencereler) {
            guard let oge = g_list_model_get_item(pencereler, sira) else { continue }
            g_object_unref(oge)
            let pencere = oge.assumingMemoryBound(to: GtkWindow.self)
            if gtk_window_get_transient_for(pencere) == nd_window(ust) { diyalog = pencere }
        }
        let acik = try XCTUnwrap(diyalog)
        let yuzey = try XCTUnwrap(gtk_native_get_surface(OpaquePointer(acik)))
        diyalogKimligi = UInt(gdk_x11_surface_get_xid(yuzey))
        XCTAssertTrue(donguyleBekle { gozcu.odak == diyalogKimligi }, "Diyalog açılınca odağı almalı.")

        gtk_dialog_response(UnsafeMutableRawPointer(acik).assumingMemoryBound(to: GtkDialog.self), 2)
        XCTAssertTrue(donguyleBekle { yanit != nil })
        XCTAssertEqual(yanit, 2)
        XCTAssertTrue(odaktanCikti, "Yanıt işlenirken klavye odağı kapanan diyalogda kaldı.")
    }
}
