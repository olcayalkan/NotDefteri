import CGtk
import Foundation
import NotDefteriCekirdek

/// Notlar klasörü dışında açılan tek dosyanın durumu. Kopyalanmaz, kendi yerinde düzenlenir.
final class DisDosyaOturumu {
    let belge: DisBelge
    let markdownMi: Bool
    /// Biçimli görünümde dosyanın dokunulmayan yazımını koruyan eşleme. Ham görünüme
    /// geçerken atılmaz; ham metin değişmediyse aynı eşleme ve belge yeniden kullanılır.
    var esleme: BicimliEsleme?
    /// Eşlemenin kurulduğu kaynak metin; ham görünümden dönüşte bayt bayt karşılaştırma için saklanır.
    var eslemeMetni: String?
    var ham: Bool
    /// Kullanıcı dış değişiklik sorusunu erteledi; otomatik kayıt aynı soruyu yinelemez.
    var soruErtelendi = false

    init(belge: DisBelge, markdownMi: Bool) {
        self.belge = belge
        self.markdownMi = markdownMi
        ham = !markdownMi
    }
}

extension LinuxEditor {
    private static let markdownUzantilari: Set<String> = ["md", "markdown", "mdown", "mkd", "mkdn"]
    private static let hamYolu = ["Görünüm", "Ham Markdown"]
    private static let sarYolu = ["Görünüm", "Ham Metinde Satırları Kaydır"]

    /// Ham görünüm açık ve ekranda (ana sayfa değil).
    var hamGorunumEtkin: Bool { disOturum?.ham == true && !anaSayfaAcik }

    /// Göreli görsel ve bağların tabanı.
    var belgeKlasoru: URL? {
        mevcutURL.map { disOturum == nil ? sayfaKlasoru($0) : Self.dosyaKlasoru($0) }
    }

    private static func dosyaKlasoru(_ url: URL) -> URL { url.resolvingSymlinksInPath().deletingLastPathComponent() }

    func belgeAdi(_ url: URL) -> String { disOturum == nil ? sayfaAdi(url) : url.lastPathComponent }

    func basligiYenile() {
        guard let url = mevcutURL else { return }
        if disOturum == nil { pencere?.basligiAyarla(sayfaYolu(url)) } else { pencere?.dosyaBasligiAyarla(url) }
    }

    // MARK: Kurulum

    func disDosyaKur(_ pencere: LinuxPencere) {
        hamMetin.degisti = { [weak self] in self?.hamMetinDegisti() }
        pencere.menuEkle(Self.hamYolu, kisayol: "<Control><Shift>m") { [weak self] in self?.gorunumuDegistir() }
        pencere.menuEkle(Self.sarYolu, kisayol: nil) { [weak self] in
            LinuxHamMetin.satirKaydir.toggle()
            self?.hamMetin.sarmayiUygula()
            self?.disDosyaMenusunuYenile()
        }
        pencere.gorunumDugmesiIstendi = { [weak self] in self?.gorunumuDegistir() }
        durumDegisti.append { [weak self] in self?.disDosyaMenusunuYenile() }
        disDosyaMenusunuYenile()
    }

    private func disDosyaMenusunuYenile() {
        let markdown = disOturum?.markdownMi == true && !anaSayfaAcik
        pencere?.menuDurumu(Self.hamYolu, etkin: markdown, isaretli: markdown && disOturum?.ham == true)
        pencere?.menuDurumu(Self.sarYolu, etkin: true, isaretli: LinuxHamMetin.satirKaydir)
        pencere?.gorunumDugmesiniAyarla(markdown ? (disOturum?.ham == true ? .ham : .bicimli) : nil)
    }

    // MARK: Açma

    /// "Birlikte aç" birden çok dosya verebilir; pencere tek belgelidir, açılmayanlar bildirilir.
    func dosyalariAc(_ urller: [URL], yerelOlmayan: Int = 0) {
        guard let ilk = urller.first else { return }
        LinuxDiyalog.modalKapaninca { [weak self] in
            guard let self else { return }
            self.dosyaAc(ilk) { [weak self] tamam in
                guard tamam, urller.count + yerelOlmayan > 1 else { return }
                var satirlar = urller.dropFirst().map { "• " + $0.lastPathComponent }
                if yerelOlmayan > 0 { satirlar.append("• Bu bilgisayarda olmayan \(yerelOlmayan) dosya") }
                let kalan = satirlar.joined(separator: "\n")
                // Önceki modal pencere tam kapanmadan bildirim açılmamalı.
                LinuxDiyalog.modalKapaninca { [weak self] in
                    guard let self else { return }
                    self.diyalog("Yalnızca ilk dosya açıldı", "Aynı anda tek dosya açılabiliyor. Açılmayanlar:\n\(kalan)",
                                 dugmeler: ["Tamam"]) { _ in }
                }
            }
        }
    }

    /// Dosya bir notun kendisiyse not olarak, değilse yerinde düzenlenen dış dosya olarak açılır.
    func dosyaAc(_ verilen: URL, tamam: @escaping (Bool) -> Void = { _ in }) {
        // Açık modal pencere varsa istek kapanana kadar sırada bekler; açma belgeyi değiştirmez.
        LinuxDiyalog.modalKapaninca { [weak self] in
            guard let self else { tamam(false); return }
            self.dosyaAcModalKapali(verilen, tamam: tamam)
        }
    }

    private func dosyaAcModalKapali(_ verilen: URL, tamam: @escaping (Bool) -> Void) {
        let url = verilen.standardizedFileURL
        bayatlayincaYinele(islem: { [weak self] bitti in
            guard let self else { bitti(false, nil); return }
            if notDosyasiMi(url) {
                // islemOncesi açık diyaloğun arkasında sıraya girer; notuAc o durumda isteği düşürürdü.
                self.islemOncesi({ [weak self] in
                    if let self {
                        self.notuAcKararli(url) { oldu, neden in bitti(oldu, neden) }
                    } else { bitti(false, nil) }
                }, iptal: { neden in bitti(false, neden) })
                return
            }
            if self.disOturum != nil, self.mevcutURL == url {
                self.pencere?.icerigiGoster(anaSayfa: false)
                self.diskleEsitle()
                bitti(true, nil)
                return
            }
            self.islemOncesi({ [weak self] in bitti(self?.disDosyayiAc(url) ?? false, nil) },
                             iptal: { neden in bitti(false, neden) })
        }, tamam: tamam)
    }

    /// Soğuk açılışta Ana Sayfa geçişi `nesil`i değiştirip sıradaki açmayı düşürüyordu; kullanıcının
    /// istediği dosya sessizce açılmadan kalmasın. Yalnızca bayatlamada yinelenir; kullanıcı
    /// "İptal" dediyse aynı soru yeniden sorulmaz.
    private func bayatlayincaYinele(_ kalan: Int = 5,
                                    islem: @escaping (@escaping (Bool, IslemIptali?) -> Void) -> Void,
                                    tamam: @escaping (Bool) -> Void) {
        let beklenen = nesil
        islem { [weak self] oldu, iptal in
            guard let self, !oldu, iptal == .bayat, self.nesil != beklenen, kalan > 0,
                  !self.diyalogAcik, !self.yokEdildi else { tamam(oldu); return }
            Platform.anaIsParcaciginda { self.bayatlayincaYinele(kalan - 1, islem: islem, tamam: tamam) }
        }
    }

    private func disDosyayiAc(_ url: URL) -> Bool {
        do {
            let belge = try DisBelge(url: url, yaz: DisDosyaYazici.yaz)
            disOturum = DisDosyaOturumu(belge: belge, markdownMi: Self.markdownUzantilari.contains(url.pathExtension.lowercased()))
            disBelgeyiGoster(url, metin: belge.metin.gorunen, sessiz: false)
            notSecimiBildir?(nil)
            let odak = hamGorunumEtkin ? hamMetin.metinGorunumu : metinGorunumu
            gtk_widget_grab_focus(odak)
            return true
        } catch {
            diyalog("Dosya açılamadı", "\"\(url.lastPathComponent)\": \(error.localizedDescription)", dugmeler: ["Tamam"]) { _ in }
            return false
        }
    }

    /// Metni etkin görünüme yükler; diske dokunmaz.
    private func disBelgeyiGoster(_ url: URL, metin: String, sessiz: Bool) {
        guard let oturum = disOturum else { return }
        if oturum.ham {
            // Eşleme korunur: hamda değişiklik olmazsa biçimliye dönüşte aynı belge kullanılır.
            hamMetin.yukle(metin)
            // Biçimli tampon boşaltılır: eklentiler eski belgenin konumlarını tutmasın.
            belgeyiYukle(url, icerik: metin, ustbilgi: SayfaUstbilgisi(), belge: NSAttributedString(string: ""), sessiz: sessiz)
        } else {
            let esleme: BicimliEsleme
            if let eski = oturum.esleme, oturum.eslemeMetni?.utf8.elementsEqual(metin.utf8) == true {
                esleme = eski
            } else {
                // Eski eşleme yenisi kurulmadan önce bırakılır; iki büyük belge aynı anda tutulmaz.
                oturum.esleme = nil
                esleme = BicimliEsleme(asil: metin, klasor: Self.dosyaKlasoru(url))
                oturum.esleme = esleme
                oturum.eslemeMetni = metin
            }
            belgeyiYukle(url, icerik: metin, ustbilgi: esleme.ustbilgi, belge: esleme.belge, sessiz: sessiz)
            hamMetin.yukle("")
        }
    }

    // MARK: Görünüm

    /// Biçimli ↔ ham. Metin bellekte çevrilir, dosyaya yazılmaz; kaydedilmemiş değişiklik bekleyen kayda kalır.
    func gorunumuDegistir() {
        guard let oturum = disOturum, oturum.markdownMi, !anaSayfaAcik, !diyalogAcik, let url = mevcutURL else { return }
        let metin: String
        switch disMetin() {
        case .success(let m): metin = m
        case .failure(let hata):
            diyalog("Görünüm değiştirilemedi", hata.localizedDescription, dugmeler: ["Tamam"]) { _ in }
            return
        }
        let duzenlendi = kaydedici.duzenlendiMi, oran = kaydirmaOrani(etkinKaydirma)
        oturum.ham.toggle()
        disBelgeyiGoster(url, metin: metin, sessiz: true)
        if duzenlendi { degisikligiIsaretle() }
        durumuBildir()
        gtk_widget_grab_focus(oturum.ham ? hamMetin.metinGorunumu : metinGorunumu)
        Platform.anaIsParcaciginda { [weak self] in
            guard let self, !self.yokEdildi, self.disOturum === oturum else { return }
            let ayar = gtk_scrolled_window_get_vadjustment(OpaquePointer(self.etkinKaydirma))!
            gtk_adjustment_set_value(ayar, oran * max(0, gtk_adjustment_get_upper(ayar) - gtk_adjustment_get_page_size(ayar)))
        }
    }

    private var etkinKaydirma: UnsafeMutablePointer<GtkWidget> { disOturum?.ham == true ? hamMetin.widget : kaydirma }

    private func kaydirmaOrani(_ widget: UnsafeMutablePointer<GtkWidget>) -> Double {
        let ayar = gtk_scrolled_window_get_vadjustment(OpaquePointer(widget))!
        let alan = gtk_adjustment_get_upper(ayar) - gtk_adjustment_get_page_size(ayar)
        return alan > 0 ? gtk_adjustment_get_value(ayar) / alan : 0
    }

    // MARK: Kayıt

    private func hamMetinDegisti() {
        guard disOturum?.ham == true else { return }
        nesil &+= 1
        degisikligiIsaretle()
    }

    private func degisikligiIsaretle() {
        kaydedici.degisiklikIsaretle()
        kaydiYenidenDene()
    }

    private struct MetinHatasi: LocalizedError { let errorDescription: String? }

    /// Dosyaya gidecek metin (LF).
    private func disMetin() -> Result<String, Error> {
        guard let oturum = disOturum else { return .failure(MetinHatasi(errorDescription: "Açık dosya yok.")) }
        if oturum.ham { return .success(hamMetin.metin) }
        if let neden = adaptor.aynalamaHatasi() { return .failure(MetinHatasi(errorDescription: neden)) }
        guard !tabloUyumsuzlukVarMi(anlamsalBelge), let esleme = oturum.esleme else {
            return .failure(MetinHatasi(errorDescription: "Tablo görseli modeliyle uyuşmuyor ve kurtarılamadı; eski dosya korundu."))
        }
        return .success(esleme.kaydedilecek(anlamsalBelge, ustbilgi: ustbilgi))
    }

    func disDosyaKaydetKomutu(_ url: URL) {
        guard let oturum = disOturum else { return }
        oturum.soruErtelendi = false
        kayitHatasiBildirildi = false // Kullanıcı kendisi kaydediyor; neden yeniden söylenir.
        if kaydedici.duzenlendiMi {
            _ = kaydetSonucu(url, bildir: true)
            return
        }
        // Düzenleme yokken de Ctrl+S diskteki durumu denetler; okuma bir kez yapılır.
        switch oturum.belge.diskHali() {
        case .ayni:
            break
        case .degisti:
            disDosyayiYenile(url)
        case .yok:
            silinmeyiSor(url)
        case .okunamadi(let neden):
            _ = kayitHatasi(neden, url: url, bildir: true)
        }
    }

    func disDosyayiKaydet(_ url: URL, bildir: Bool, onaylananDis: Data? = nil, yenidenOlustur: Bool = false) -> KayitSonucu {
        guard let oturum = disOturum else { return .degisiklikYok }
        let metin: String
        switch disMetin() {
        case .success(let m): metin = m
        case .failure(let hata): return .hata(kayitHatasi(hata.localizedDescription, url: url, bildir: bildir))
        }
        switch oturum.belge.kaydet(metin, onaylananDis: onaylananDis, yenidenOlustur: yenidenOlustur) {
        case .gerekmedi:
            kayitTamam(oturum)
            return .degisiklikYok
        case .yazildi:
            kayitTamam(oturum)
            return .yazildi
        case .disaridaDegisti(let dis):
            if bildir { disDegisikligiSor(url, dis: dis) }
            return .hata("Dosya başka bir program tarafından değiştirilmiş; üzerine yazılmadı. Seçim yapmak için Ctrl+S'ye basın.")
        case .silinmis:
            if bildir { silinmeyiSor(url) }
            return .hata("Dosya yerinde yok (silinmiş ya da taşınmış). Yeniden oluşturmak için Ctrl+S'ye basın.")
        case .hata(let neden):
            return .hata(kayitHatasi(neden, url: url, bildir: bildir))
        }
    }

    private func kayitTamam(_ oturum: DisDosyaOturumu) {
        kaydedici.temizIsaretle()
        kaydedici.bekleyeniIptalEt()
        oturum.soruErtelendi = false
        kayitHatasiBildirildi = false
        bekleyenKayitHatasi = nil
        durumuBildir()
    }

    private func disDegisikligiSor(_ url: URL, dis: Data) {
        guard let oturum = disOturum, !oturum.soruErtelendi else { return }
        kaydedici.bekleyeniIptalEt()
        let gosterildi = diyalog("Dosya dışarıda da değişti",
                "\"\(url.lastPathComponent)\" siz düzenlerken başka bir program tarafından değiştirildi. Henüz üzerine yazılmadı.\n\nBenimkini Kaydet: dışarıdaki değişiklikler silinir.\nDiskteki Sürümü Aç: sizin kaydedilmemiş değişiklikleriniz silinir.",
                dugmeler: ["Şimdi Değil", "Diskteki Sürümü Aç", "Benimkini Kaydet"]) { [weak self] secilen in
            guard let self, self.disOturum === oturum else { return }
            switch secilen {
            case 2: self.disDosyayiYenile(url)
            // Soru açıkken dosya yine değiştiyse onay eskisi içindir; yeniden sorulur.
            case 3: _ = self.disDosyayiKaydet(url, bildir: true, onaylananDis: dis)
            default: oturum.soruErtelendi = true
            }
        }
        if !gosterildi { kaydiYenidenDene() }
    }

    private func silinmeyiSor(_ url: URL) {
        guard let oturum = disOturum, !oturum.soruErtelendi else { return }
        kaydedici.bekleyeniIptalEt()
        let gosterildi = diyalog("Dosya yerinde yok",
                "\"\(url.lastPathComponent)\" silinmiş ya da taşınmış. Yazdıklarınız pencerede duruyor.",
                dugmeler: ["Şimdi Değil", "Yeniden Oluştur"]) { [weak self] secilen in
            guard let self, self.disOturum === oturum else { return }
            guard secilen == 2 else { oturum.soruErtelendi = true; return }
            _ = self.disDosyayiKaydet(url, bildir: true, yenidenOlustur: true)
        }
        if !gosterildi { kaydiYenidenDene() }
    }

    /// Başka diyalog açıkken soru gösterilemez; unutulmasın diye otomatik kayıt yeniden kurulur.
    func kaydiYenidenDene() {
        guard kaydedici.duzenlendiMi, !anaSayfaAcik else { return }
        kaydedici.zamanlayiciKur { [weak self] in self?.otomatikKaydet() }
    }

    // MARK: Dış değişiklik

    /// Düzenleme yoksa sessizce yenilenir; varsa kullanıcıya sorulur.
    func disDosyayiEsitle() {
        guard let oturum = disOturum, let url = mevcutURL, !diyalogAcik else { return }
        guard case .degisti(let dis) = oturum.belge.diskHali() else { return }
        if kaydedici.duzenlendiMi { disDegisikligiSor(url, dis: dis) } else { disDosyayiYenile(url) }
    }

    private func disDosyayiYenile(_ url: URL) {
        guard let oturum = disOturum else { return }
        do { try oturum.belge.yenidenYukle() }
        catch {
            guard !oturum.soruErtelendi else { return }
            oturum.soruErtelendi = true
            diyalog("Dosya yenilenemedi", "\"\(url.lastPathComponent)\" dışarıda değişti ama yeni hâli açılamıyor. Dosyaya dokunulmadı.\n\nNeden: \(error.localizedDescription)",
                    dugmeler: ["Tamam"]) { _ in }
            return
        }
        oturum.soruErtelendi = false
        // Dış tazelemede eski eşleme geçersizdir; yeni içerik için yeniden kurulur.
        oturum.esleme = nil
        oturum.eslemeMetni = nil
        let eskiImlec = LinuxMetinDonusumu.secim(tampon).location, hamImlec = hamMetin.imlec
        let ayar = gtk_scrolled_window_get_vadjustment(OpaquePointer(etkinKaydirma))!
        let deger = gtk_adjustment_get_value(ayar)
        disBelgeyiGoster(url, metin: oturum.belge.metin.gorunen, sessiz: true)
        if oturum.ham {
            hamMetin.imlec = hamImlec
            Platform.anaIsParcaciginda { [weak self] in
                guard let self, !self.yokEdildi, self.disOturum === oturum else { return }
                gtk_adjustment_set_value(ayar, deger)
            }
        } else {
            konumuGeriKoy(url, imlec: eskiImlec, kaydirma: deger)
        }
    }
}

/// Dosya notlar ağacının görünür bir sayfası mı? Geçmiş ve çöp gibi gizli klasörler not değildir.
private func notDosyasiMi(_ url: URL) -> Bool {
    guard url.pathExtension.lowercased() == "md", let cozulmus = try? notlarYolunuDogrula(url) else { return false }
    let kok = notlarKlasoru().resolvingSymlinksInPath().standardizedFileURL.pathComponents
    let parcalar = cozulmus.pathComponents.dropFirst(kok.count)
    // Ağacın göstermediği klasörler (SayfaAgaci): içlerindeki .md sıradan bir dosyadır.
    return !parcalar.contains { $0.hasPrefix(".") } && !parcalar.dropLast().contains {
        $0.caseInsensitiveCompare("ekler") == .orderedSame || $0.caseInsensitiveCompare(kGorsellerKlasorAdi) == .orderedSame
    }
}
