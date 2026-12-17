import CGtk
import Foundation
import NotDefteriCekirdek

/// macOS Tema.swift + bileşen renklerinin Linux karşılığı.
final class LinuxTema {
    private typealias RGB = (r: Double, g: Double, b: Double)
    private typealias Palet = (zemin: RGB, baslik: RGB, panel: RGB, metin: RGB, koyu: Bool)
    // Tema.swift ile aynı sıra ve RGB değerleri; zeminler `zemin()`, kağıt başlık/paneli `cerceve()` ile koyulaşır.
    private static let renkler: [Palet] = [
        (zemin(0.84, 0.81, 0.73), cerceve(0.78, 0.74, 0.65), cerceve(0.80, 0.77, 0.69), (0, 0, 0), false),
        (zemin(23.0 / 255, 20.0 / 255, 33.0 / 255), zemin(16.0 / 255, 14.0 / 255, 24.0 / 255),
         zemin(33.0 / 255, 29.0 / 255, 43.0 / 255), (0.95, 0.94, 0.97), true),
        (zemin(0.79, 0.83, 0.76), cerceve(0.72, 0.77, 0.70), cerceve(0.75, 0.80, 0.73), (0, 0, 0), false),
        (zemin(0.80, 0.80, 0.80), cerceve(0.73, 0.73, 0.73), cerceve(0.76, 0.76, 0.76), (0, 0, 0), false)
    ]
    /// `renkler` ile aynı sıra; Görünüm > Tema menüsü bunu listeler.
    static let adlar = ["Sepya", "Terminal", "Yeşilimsi Kağıt", "Gri Kağıt"]
    static var koyuMu: Bool { renkler.indices.contains(gTemaIndex) && renkler[gTemaIndex].koyu }
    static var metinRengi: String { css(renkler.indices.contains(gTemaIndex) ? renkler[gTemaIndex].metin : renkler[0].metin) }
    private static func zemin(_ r: Double, _ g: Double, _ b: Double, oran: Double = kTemaZeminParlakligi) -> RGB {
        (r * oran, g * oran, b * oran)
    }
    /// Kağıt temasının başlık ve paneli editörden ayrışsın diye ek koyulaşır (bkz. Tema.swift).
    private static func cerceve(_ r: Double, _ g: Double, _ b: Double) -> RGB {
        zemin(r, g, b, oran: kTemaZeminParlakligi * kTemaCerceveParlakligi)
    }
    private let display: OpaquePointer
    private let saglayici = gtk_css_provider_new()!

    init(display: OpaquePointer) {
        self.display = display
        gtk_style_context_add_provider_for_display(display, nd_style_provider(saglayici),
                                                   guint(GTK_STYLE_PROVIDER_PRIORITY_APPLICATION))
        uygula()
    }

    deinit {
        gtk_style_context_remove_provider_for_display(display, nd_style_provider(saglayici))
        g_object_unref(UnsafeMutableRawPointer(saglayici))
    }

    /// Açık temada tonu koyulaştırır, koyu temada açar. Tamsayı 0–255 yazılır:
    /// GTK açılışta sistem yerel ayarını devreye alır, String(format:) Türkçe sistemde "84,0%"
    /// üretiyordu; geçersiz CSS rengi arka planı şeffaf bırakıyordu (Zorin OS).
    private static func css(_ c: RGB, tonFarki miktar: Double = 0, koyuTema: Bool = false) -> String {
        func y(_ d: Double) -> Int {
            let ayarlanmis = koyuTema ? d + miktar : d - miktar
            return Int((min(max(ayarlanmis, 0), 1) * 255).rounded())
        }
        return "rgb(\(y(c.r)),\(y(c.g)),\(y(c.b)))"
    }

    func uygula() {
        if !Self.renkler.indices.contains(gTemaIndex) { gTemaIndex = 0 }
        let tema = Self.renkler[gTemaIndex]
        let css = """
        @define-color nd-zemin \(Self.css(tema.zemin));
        @define-color nd-baslik \(Self.css(tema.baslik));
        @define-color nd-panel \(Self.css(tema.panel));
        @define-color nd-grup \(Self.css(tema.panel, tonFarki: 0.07, koyuTema: tema.koyu));
        @define-color nd-secim \(Self.css(tema.panel, tonFarki: 0.14, koyuTema: tema.koyu));
        @define-color nd-odak \(Self.css(tema.panel, tonFarki: 0.16, koyuTema: tema.koyu));
        @define-color nd-metin \(Self.css(tema.metin));
        @define-color nd-koyu-gri \(tema.koyu ? "alpha(@nd-metin, 0.72)" : "#333333");
        @define-color nd-metin-secimi \(tema.koyu ? "@nd-secim" : "#b3d7ff");

        window.notdefteri { background-color: @nd-zemin; color: @nd-metin; }
        .notdefteri label { color: inherit; }

        /* Başlık çubuğu: macOS BaslikCubugu — çerçevesiz, koyu gri simgeler, sabitlenince turuncu. */
        .notdefteri .nd-baslik { background-image: none; background-color: @nd-baslik; color: @nd-koyu-gri; box-shadow: none; }
        .notdefteri .nd-baslik button { background-image: none; background-color: transparent; box-shadow: none; border: none; color: @nd-koyu-gri; }
        .notdefteri .nd-baslik button:hover { background-color: alpha(@nd-metin, 0.07); }
        .notdefteri .nd-baslik button:checked { background-color: transparent; color: #ff9500; }
        /* ☰ menü açıkken de :checked olur; turuncu yalnız sabitlemeye ait. */
        .notdefteri .nd-baslik menubutton button:checked { background-color: alpha(@nd-metin, 0.07); color: @nd-koyu-gri; }

        /* Kenar panel: macOS KenarPaneli. */
        .notdefteri .nd-kenar-panel, .notdefteri .nd-kenar-panel listview { background-color: @nd-panel; color: @nd-metin; }
        .notdefteri .nd-kenar-panel listview row:selected, .notdefteri .nd-kenar-panel row:selected { background-color: alpha(@nd-secim, 0.35); color: @nd-metin; }
        .notdefteri .nd-kenar-panel image { color: alpha(@nd-metin, 0.45); }
        .notdefteri .nd-kenar-panel expander title label { color: alpha(@nd-metin, 0.5); font-weight: bold; font-size: 11px; }
        .notdefteri .nd-kenar-panel entry { background-image: none; background-color: @nd-grup; border: none; border-radius: 7px; box-shadow: none; outline: none; color: @nd-metin; }
        .notdefteri .nd-kenar-panel entry:focus-within { background-color: @nd-odak; }
        .notdefteri .nd-kenar-panel entry image { color: alpha(@nd-metin, 0.65); }
        .notdefteri .nd-kenar-panel button.nd-duz-dugme { background-image: none; background-color: transparent; box-shadow: none; border: none; color: @nd-metin; }
        .notdefteri .nd-kenar-panel button.nd-duz-dugme:hover { background-color: alpha(@nd-metin, 0.07); }
        .notdefteri .nd-kenar-panel button.nd-ana-sayfa label { font-weight: bold; font-size: 15px; }
        .notdefteri list { background-color: transparent; color: @nd-metin; }
        .notdefteri list row:selected { background-color: alpha(@nd-secim, 0.35); color: @nd-metin; }

        /* B1/B2/B3/Aa ve A−/punto/A+: macOS'taki gibi panelden koyu (0.07), köşeleri 7 px yuvarlak gruplar. */
        .notdefteri .nd-serit { background-color: @nd-grup; border-radius: 7px; padding: 2px; }
        .notdefteri .nd-serit button, .notdefteri .nd-serit label { background-image: none; background-color: transparent; box-shadow: none; border: none; color: @nd-koyu-gri; font-weight: bold; min-height: 24px; padding: 2px 4px; border-radius: 6px; }
        .notdefteri .nd-serit button:hover { background-color: alpha(@nd-metin, 0.07); }
        .notdefteri .nd-serit button:active { background-color: alpha(@nd-metin, 0.14); }
        .notdefteri .nd-serit label.dim-label { font-weight: normal; color: alpha(@nd-metin, 0.6); opacity: 1; }
        .notdefteri .nd-serit:disabled button, .notdefteri .nd-serit:disabled label { color: alpha(@nd-metin, 0.3); }

        /* Editör: tema metni, macOS (aqua) seçim rengi. */
        .notdefteri .nd-editor, .notdefteri .nd-editor textview, .notdefteri .nd-editor textview text { background-color: @nd-zemin; color: @nd-metin; caret-color: @nd-metin; }
        .notdefteri textview text selection { background-color: @nd-metin-secimi; color: @nd-metin; }
        /* Kod bloğu Kopyala: kutunun içinde sağ üstte yalnız simge; fare kutunun üstündeyken görünür. */
        .notdefteri .nd-kod-araci { background-color: @nd-zemin; border: 1px solid alpha(@nd-metin, 0.14); border-radius: 6px; padding: 0; min-height: 0; }
        .notdefteri .nd-kod-araci button { background-image: none; background-color: transparent; box-shadow: none; border: none; border-radius: 5px; min-height: 0; min-width: 0; padding: 3px; color: alpha(@nd-metin, 0.6); -gtk-icon-size: 14px; }
        .notdefteri .nd-kod-araci button:hover { background-color: alpha(@nd-metin, 0.07); color: @nd-metin; }
        /* Başlık katlama oku: kutusuz, tamamen sol boşlukta, başlık satırının ortasında. */
        .notdefteri .nd-katlama-oku { background-image: none; background-color: transparent; box-shadow: none; border: none; border-radius: 4px; min-height: 0; min-width: 0; padding: 2px; color: alpha(@nd-metin, 0.45); -gtk-icon-size: 14px; }
        .notdefteri .nd-katlama-oku:hover { background-color: alpha(@nd-metin, 0.07); color: @nd-metin; }

        /* İçindekiler: macOS IcindekilerPaneli — tema metni farklı opaklıklarda. */
        .notdefteri .nd-icindekiler { border-radius: 8px; }
        .notdefteri .nd-icindekiler.acik { background-color: alpha(@nd-panel, 0.95); box-shadow: 0 2px 8px alpha(black, 0.15); }
        .notdefteri .nd-icindekiler button { background-image: none; background-color: transparent; box-shadow: none; border: none; min-height: 0; padding: 3px 6px; color: alpha(@nd-metin, 0.58); }
        .notdefteri .nd-icindekiler button:hover { background-color: alpha(@nd-metin, 0.07); }
        .notdefteri .nd-icindekiler .nd-cizgi { background-color: alpha(@nd-metin, 0.3); border-radius: 1px; }
        .notdefteri .nd-icindekiler button.nd-etkin { color: alpha(@nd-metin, 0.9); font-weight: bold; }
        .notdefteri .nd-icindekiler button.nd-etkin .nd-cizgi { background-color: alpha(@nd-metin, 0.8); }

        /* Yüzer paneller (seçim çubuğu, blok menüsü, bulucu, renk ve bağlam menüleri): macOS YuzerPanel
           gibi kenar panel renginde; düğmeler çerçevesiz. */
        .notdefteri popover > contents, .notdefteri popover > arrow { background-color: @nd-panel; color: @nd-metin; }
        .notdefteri popover button { background-image: none; background-color: transparent; box-shadow: none; border: none; color: @nd-metin; }
        .notdefteri popover button:hover, .notdefteri popover modelbutton:hover,
        .notdefteri popover modelbutton:focus, .notdefteri popover modelbutton:selected { background-color: alpha(@nd-metin, 0.07); color: @nd-metin; }
        .notdefteri popover modelbutton arrow { color: alpha(@nd-metin, 0.45); }
        .notdefteri popover entry { background-image: none; background-color: @nd-grup; border: none; box-shadow: none; outline: none; color: @nd-metin; }
        .notdefteri popover entry:focus-within { background-color: @nd-odak; box-shadow: none; outline: none; }
        .notdefteri popover list, .notdefteri popover row { background-color: transparent; color: @nd-metin; }

        /* Seçili menü/liste öğesi (blok menüsü, bulucu): mavi yerine kağıt tonu. */
        .notdefteri .nd-etkin { background-image: none; background-color: alpha(@nd-secim, 0.35); color: @nd-metin; font-weight: bold; }
        .notdefteri .nd-icindekiler button.nd-etkin { background-color: transparent; }
        """
        gtk_css_provider_load_from_data(saglayici, css, -1)
    }
}
