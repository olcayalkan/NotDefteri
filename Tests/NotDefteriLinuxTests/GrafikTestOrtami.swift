import CGtk
import Foundation

/// GTK başarısız ilk denemeden sonra ikinci çağrıda true dönebilir.
/// Tüm test sınıfları aynı sonucu paylaşır; gerçek ekran olmadan pencere kurulmaz.
enum GrafikTestOrtami {
    static let hazir: Bool = gtk_init_check() != 0 && gdk_display_get_default() != nil

    /// GLib ana bağlamını iter. macOS'ta GDK'nın CFRunLoop gözlemcisi GLib'i zaten iter;
    /// `g_main_context_iteration` doğrudan çağrılınca GDK, kendi otomatik boşaltma havuzunu
    /// CFRunLoop dışında (current_loop_level == 0) boşaltıp yeniden kuruyor. Bu havuz XCTest'in
    /// havuzunun içinde kaldığı için sonraki testte "autorelease pool page corrupted" çökmesi olur.
    /// Bu yüzden macOS'ta yalnız RunLoop çalıştırılır; Linux'ta davranış değişmez.
    static func glibDongusu(_ sure: TimeInterval = 0) {
        #if canImport(Darwin)
        RunLoop.current.run(until: Date().addingTimeInterval(sure > 0 ? sure : 0.001))
        #else
        while g_main_context_iteration(nil, 0) != 0 {}
        if sure > 0 { RunLoop.current.run(until: Date().addingTimeInterval(sure)) }
        #endif
    }

    /// Tek GLib turu; Linux'ta `g_main_context_iteration`, macOS'ta kısa RunLoop turu.
    static func glibTuru() -> Int32 {
        #if canImport(Darwin)
        RunLoop.current.run(until: Date().addingTimeInterval(0.0003))
        return 1
        #else
        return g_main_context_iteration(nil, 0)
        #endif
    }

    /// Belirtilen süre boyunca olay işle. Linux'ta eski `g_usleep` davranışı korunur.
    static func beklemeDongusu(_ saniye: TimeInterval) {
        #if canImport(Darwin)
        RunLoop.current.run(until: Date().addingTimeInterval(saniye))
        #else
        while g_main_context_iteration(nil, 0) != 0 {}
        g_usleep(gulong(saniye * 1_000_000))
        #endif
    }
}
