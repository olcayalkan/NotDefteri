import CGtk
import Foundation
import NotDefteriCekirdek

/// Dış dosyanın ham metni: eş aralıklı, biçimsiz GtkTextView. Markdown yorumlanmaz; geri alma GTK'nindir.
final class LinuxHamMetin {
    let widget = gtk_scrolled_window_new()!
    let metinGorunumu = gtk_text_view_new()!
    private let gorunum: UnsafeMutablePointer<GtkTextView>
    private let tampon: UnsafeMutablePointer<GtkTextBuffer>
    private var yukleniyor = false
    /// Kullanıcı düzenlemesi; `yukle` bildirmez.
    var degisti: (() -> Void)?

    private static let sarAnahtari = "hamMetinSatirKaydir"
    static var satirKaydir: Bool {
        get { gAyarlar.object(forKey: sarAnahtari) as? Bool ?? true }
        set { gAyarlar.set(newValue, forKey: sarAnahtari) }
    }

    init() {
        gorunum = UnsafeMutableRawPointer(metinGorunumu).assumingMemoryBound(to: GtkTextView.self)
        tampon = gtk_text_view_get_buffer(gorunum)!
        gtk_widget_add_css_class(metinGorunumu, "nd-metin")
        gtk_text_view_set_monospace(gorunum, 1)
        gtk_text_view_set_accepts_tab(gorunum, 1)
        for kenar in [gtk_text_view_set_top_margin, gtk_text_view_set_bottom_margin] { kenar(gorunum, 12) }
        for kenar in [gtk_text_view_set_left_margin, gtk_text_view_set_right_margin] { kenar(gorunum, Int32(kEditorYanPayi)) }
        let kaydirici = OpaquePointer(widget)
        gtk_scrolled_window_set_policy(kaydirici, GTK_POLICY_AUTOMATIC, GTK_POLICY_AUTOMATIC)
        gtk_scrolled_window_set_child(kaydirici, metinGorunumu)
        gtk_widget_set_vexpand(widget, 1)
        gtk_widget_set_hexpand(widget, 1)
        gtk_widget_set_visible(widget, 0)
        sarmayiUygula()
        // GTK yalnız Ctrl+Shift+Z'yi yineler; biçimli görünümdeki Ctrl+Y burada da çalışsın.
        let tuslar = gtk_shortcut_controller_new()!
        gtk_shortcut_controller_add_shortcut(nd_shortcut_controller(tuslar), gtk_shortcut_new(
            gtk_shortcut_trigger_parse_string("<Control>y"), GtkKoprusu.kisayolEylemi { [weak self] in self?.geriAl(ileri: true) }))
        gtk_widget_add_controller(metinGorunumu, tuslar)
        GtkKoprusu.sinyalBagla(UnsafeMutableRawPointer(tampon), "changed") { [weak self] in
            guard let self, !self.yukleniyor else { return }
            self.degisti?()
        }
    }

    /// Kapalıyken uzun satırlar yatay kayar; sütun hizası pencere genişliğinden etkilenmez.
    func sarmayiUygula() {
        gtk_text_view_set_wrap_mode(gorunum, Self.satirKaydir ? GTK_WRAP_WORD_CHAR : GTK_WRAP_NONE)
    }

    var metin: String {
        var bas = GtkTextIter(), son = GtkTextIter()
        gtk_text_buffer_get_bounds(tampon, &bas, &son)
        guard let ham = gtk_text_buffer_get_text(tampon, &bas, &son, 1) else { return "" }
        defer { g_free(ham) }
        return String(cString: ham)
    }

    /// Yükleme geri alınamaz: Ctrl+Z dosyayı boşaltıp kaydettirmesin. Boş metinde de atlanmaz;
    /// yoksa önceki dosyanın geri alma geçmişi yeni dosyaya taşınır.
    func yukle(_ metin: String) {
        yukleniyor = true
        gtk_text_buffer_begin_irreversible_action(tampon)
        gtk_text_buffer_set_text(tampon, metin, Int32(metin.utf8.count))
        gtk_text_buffer_end_irreversible_action(tampon)
        yukleniyor = false
        imlec = 0
    }

    /// Karakter (Unicode skaler) konumu.
    var imlec: Int32 {
        get {
            var iter = GtkTextIter()
            gtk_text_buffer_get_iter_at_mark(tampon, &iter, gtk_text_buffer_get_insert(tampon))
            return gtk_text_iter_get_offset(&iter)
        }
        set {
            var iter = GtkTextIter()
            gtk_text_buffer_get_iter_at_offset(tampon, &iter, min(max(0, newValue), gtk_text_buffer_get_char_count(tampon)))
            gtk_text_buffer_place_cursor(tampon, &iter)
        }
    }

    func geriAl(ileri: Bool) {
        if ileri { gtk_text_buffer_redo(tampon) } else { gtk_text_buffer_undo(tampon) }
    }
}
