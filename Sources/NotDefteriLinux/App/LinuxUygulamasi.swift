import CGtk
import Foundation
import NotDefteriCekirdek

package enum LinuxUygulamasi {
    package static func calistir() -> Int32 {
        GtkKoprusu.platformuKur()
        // XFCE gibi masaüstlerinin GTK3 temaları GTK4'te renk değişkenlerini tanımlamıyor: açılışta
        // "Theme parser error" basılıyor ve renkler bozuluyordu. Tema GTK açılmadan seçilmeli;
        // kullanıcı GTK_THEME verdiyse dokunulmaz.
        // Uygulama renkleri kendi CSS sağlayıcısından gelir; sistem teması ayrıntılarını sabitlemek için
        // açık Adwaita tabanı kullanılır. Terminal teması da bu tabanın üstünde kendi koyu paletini uygular.
        if g_getenv("GTK_THEME") == nil { g_setenv("GTK_THEME", "Adwaita", 1) }
        // Wayland'de "her zaman üstte" istemi yok (GNOME/Mutter, Zorin); sabitleme düğmesi işe
        // yaramıyordu. XWayland varsa pencere X11 olarak açılır, _NET_WM_STATE_ABOVE çalışır.
        // Kullanıcı GDK_BACKEND verdiyse dokunulmaz.
        if g_getenv("GDK_BACKEND") == nil, g_getenv("WAYLAND_DISPLAY") != nil, g_getenv("DISPLAY") != nil {
            g_setenv("GDK_BACKEND", "x11", 1)
        }
        // 1 << 2: G_APPLICATION_HANDLES_OPEN (köprü bayrak adlarını içe aktarmıyor).
        guard let uygulama = gtk_application_new("com.notdefteri.uygulama", GApplicationFlags(rawValue: 1 << 2)) else {
            FileHandle.standardError.write(Data("GTK uygulaması oluşturulamadı.\n".utf8))
            return 1
        }
        defer { g_object_unref(UnsafeMutableRawPointer(uygulama)) }
        let acici = Acici(uygulama)
        GtkKoprusu.sinyalBagla(UnsafeMutableRawPointer(uygulama), "activate") { acici.goster() }
        // "Birlikte aç": dosyalar ilk süreçte de, uygulama açıkken ikinci süreçten D-Bus ile de buradan gelir.
        g_signal_connect_data(UnsafeMutableRawPointer(uygulama), "open", unsafeBitCast(dosyalarAcilacakC, to: GCallback.self),
                              Unmanaged.passRetained(acici).toOpaque(), { veri, _ in
            if let veri { Unmanaged<Acici>.fromOpaque(veri).release() }
        }, GConnectFlags(rawValue: 0))
        return g_application_run(nd_application(uygulama), CommandLine.argc, CommandLine.unsafeArgv)
    }
}

/// Tek pencereyi kurar ve dosya açma isteklerini ona yönlendirir.
private final class Acici {
    private let uygulama: UnsafeMutablePointer<GtkApplication>
    private var pencere: LinuxPencere?

    init(_ uygulama: UnsafeMutablePointer<GtkApplication>) { self.uygulama = uygulama }

    func ac(_ urller: [URL], yerelOlmayan: Int) {
        goster()
        if !urller.isEmpty { pencere?.editor?.dosyalariAc(urller, yerelOlmayan: yerelOlmayan) }
        else if yerelOlmayan > 0 {
            LinuxDiyalog.modalKapaninca { [weak self] in
                guard let pencere = self?.pencere else { return }
                LinuxDiyalog.bilgi(ust: pencere.pencere, baslik: "Dosya açılamadı",
                                   aciklama: "Yalnızca bu bilgisayardaki dosyalar açılabilir.", hata: true)
            }
        }
    }

    func goster() {
        if let mevcut = pencere {
            gtk_window_present(nd_window(mevcut.pencere))
            return
        }
        // Kenar paneli ağacı yüklemeden önce, boş ilk kurulum köküne rehberi ekle.
        _ = try? ilkKullanimKilavuzunuHazirla()
        let yeni = LinuxPencere(uygulama: uygulama)
        pencere = yeni
        let editor = LinuxEditor(pencere: yeni)
        let panel = LinuxKenarPaneli(pencere: yeni)
        yeni.editor = editor
        yeni.kenarPaneli = panel
        panel.islemOncesi = { [weak editor] devam in editor?.islemOncesi(devam) }
        panel.notSilindi = { [weak editor] silinen in editor?.bosalt(silinen: silinen) }
        panel.notYenidenAdlandirildi = { [weak editor] eski, yeni in editor?.yolDegisti(eski: eski, yeni: yeni) }
        editor.otomatikAdIstendi = { [weak panel] url, ad in panel?.otomatikAdlandir(url, yeniAd: ad) }
        editor.notSecimiBildir = { [weak panel] in panel?.acikNotuBildir($0) }
        panel.baglarYenidenYazildi = { [weak editor] in editor?.baglariYenidenYaz($0) }
        panel.anaSayfaIstendi = { [weak yeni] in yeni?.icerigiGoster(anaSayfa: true) }
        editor.kayitSonrasi.append { [weak panel] url, metin in panel?.notIceriginiArkaPlandaGuncelle(url, metin: metin) }
        LinuxEklentiler.kur(pencere: yeni, editor: editor, panel: panel)
        GtkKoprusu.sinyalBagla(UnsafeMutableRawPointer(yeni.pencere), "destroy") { [weak self] in self?.pencere = nil }
        gtk_window_present(nd_window(yeni.pencere))
    }
}

private let dosyalarAcilacakC: @convention(c) (gpointer?, UnsafeMutablePointer<OpaquePointer?>?, gint, UnsafePointer<CChar>?, gpointer?) -> Void = {
    _, dosyalar, sayi, _, veri in
    guard let dosyalar, let veri, sayi > 0 else { return }
    let yollar = (0..<Int(sayi)).compactMap { sira -> URL? in
        guard let yol = dosyalar[sira].flatMap({ g_file_get_path($0) }) else { return nil }
        defer { g_free(yol) }
        return URL(fileURLWithPath: String(cString: yol))
    }
    Unmanaged<Acici>.fromOpaque(veri).takeUnretainedValue().ac(yollar, yerelOlmayan: Int(sayi) - yollar.count)
}
