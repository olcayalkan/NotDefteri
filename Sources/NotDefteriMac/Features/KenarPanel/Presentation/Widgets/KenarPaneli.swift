import AppKit
import NotDefteriCekirdek

// MARK: - Kenar panel (arama + not ağacı + punto kısayolu)

final class KenarPaneli: NSView, NSOutlineViewDataSource, NSOutlineViewDelegate, NSTextFieldDelegate, NSMenuDelegate {

    /// Ağacın görüntülenen (arama filtresinden geçmiş) hâli.
    var kokDugumler: [AgacDugumu] = []
    /// Ağacın filtrelenmemiş hâli.
    var tumKokDugumler: [AgacDugumu] = []
    var icerikOnbellek: [URL: OnbellekGirdisi] = [:]
    let sayfaBaglantilari = SayfaBaglantilari()
    let favoriler = Favoriler()
    let copKutusu = CopKutusu()
    let copButonu = NSButton(title: "🗑 Çöp kutusu", target: nil, action: nil)
    let copPopover = NSPopover()
    let sonAcilanBolumu = KenarBolumu("Son açılanlar", anahtar: "sonAcilanlarKatli")
    var kisaYolGuncellemesiBekliyor = false
    var baglantiOnbellegiDegisti: (() -> Void)?
    var sayfaIndeksiDegisti: (() -> Void)?
    var tasinmadanOnce: (() -> Bool)?
    var baglarYenidenYazildi: (([String: String]) -> Void)?
    var aramaZamanlayicisi: Timer?
    var aramaFiltresiEtkin = false
    var acikNotURL: URL?
    private(set) var gorunumGuncellemeleriEtkin = true
    private(set) var duraklatilanAcikNotURL: URL?
    var filtreGuncellemesiBekliyor = false
    var onbellekYenilemesiBekliyor = false
    /// İçerik okuma/normalleştirme tek seri kuyrukta; büyük koleksiyonda ana thread donmaz.
    let onbellekKuyrugu = DispatchQueue(label: "NotDefteri.icerikOnbellegi", qos: .userInitiated)
    /// En son başlatılan tarama; eski nesil sonucu yeni durumu ezmez.
    var onbellekNesli = 0
    var uygulananOnbellekNesli = 0
    var onbellekKutusu = OnbellekKutusu()
    private var gosterilecekPunto = gYaziBoyutu
    private var sonYerlesimBoyutu: NSSize?
    private var temaGuncellemesiBekliyor = false

    /// Görüntülenen sıradaki notlar (klasörler hariç).
    /// Yalnızca `filtreUygula()` yazar; dışarıdan değiştirilmemeli.
    var notListesi: [URL] = []
    var tumNotlar: [URL] = []
    /// Cmd+[ / Cmd+] ile gezinme gibi, arama filtresinden etkilenmemesi gereken durumlar için tüm notlar.
    var tumNotUrlListesi: [URL] { tumNotlar }

    let anaSayfaButonu = NSButton(title: "🏠 Ana Sayfa", target: nil, action: nil)
    var anaSayfaSecili = false
    var anaSayfaIstendi: (() -> Void)?

    var notSecildi: ((URL) -> Void)?
    var notSilindi: ((URL) -> Void)?
    var notYenidenAdlandirildi: ((URL, URL) -> Void)?
    /// Kenar paneldeki punto kısayolu (A- / A+) tıklandığında tetiklenir.
    var puntoDegistirIstendi: ((CGFloat) -> Void)?
    /// Verilen klasörün içine yeni bir sayfa oluşturulması istendiğinde tetiklenir.
    var yeniSayfaIstendi: ((URL) -> Void)?
    /// Başlık düğmelerine (B1/B2/B3/Aa) basıldığında tetiklenir; 0 = normal metin.
    var baslikSeviyesiIstendi: ((Int) -> Void)?

    let tablo = KenarAgaci()
    let sayfalarBasligi = SayfalarBasligi()
    /// Ad düzenlemesi açıkken alana gelen üçüncü tıklamayı yakalar (alan olayı ağaca iletmez).
    var ucluTiklamaIzleyicisi: Any?
    /// Ad düzenlenirken gelen ağaç yenilemesi düzenleme bitene kadar bekler; yoksa satır
    /// yeniden kurulup yazılan ad kayboluyordu.
    var duzenlemeBitinceYenile = false
    /// Üç tıklanan sayfa yalnızca içeriğiyle ayrı pencerede açılır (bkz. `NotPenceresi+IcerikModu`).
    var icerikPenceresindeAcIstendi: ((URL) -> Void)?
    /// Bir dal taşındı ya da adı değişti: (eski klasör, yeni klasör, eski içerik, yeni içerik).
    /// Başka pencerelerde açık sayfaların yolu da güncellensin diye bildirilir.
    var dalTasindi: ((URL, URL, URL?, URL?) -> Void)?
    let kaydirmaGorunumu = NSScrollView()
    let aramaKutusu = NSView()
    let aramaIkonu = NSImageView()
    let aramaAlani = NSTextField()
    let aramaTemizleButonu = NSButton()
    let baslikCubugu = NSView()
    var baslikButonlari: [NSButton] = []
    let puntoCubugu = NSView()
    let puntoAzaltButonu = NSButton()
    let puntoArttirButonu = NSButton()
    let puntoEtiketi = NSTextField(labelWithString: "")
    var programatikSecimYapiliyor = false
    /// `yenile()` içindeyken tekrar çağrılmasını engeller (iç içe reloadData).
    var yenilemeSuruyor = false
    var disDenetimSuruyor = false
    var kokURL: URL?
    /// Adı yerinde düzenlenen düğüm (çift tıklama ile açılır).
    var duzenlenenDugum: AgacDugumu?
    var adDuzenlemesiIptal = false
    /// Açık bırakılan klasörler oturumlar arasında hatırlanır.
    var acikKlasorYollari: Set<String> = Set(gAyarlar.stringArray(forKey: "acikKlasorler") ?? [])

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = aktifTema.kenarPanel.cgColor

        anaSayfaButonu.isBordered = false
        anaSayfaButonu.alignment = .center
        anaSayfaButonu.attributedTitle = anaSayfaBasligi()
        anaSayfaButonu.target = self
        anaSayfaButonu.action = #selector(anaSayfaTiklandi)
        anaSayfaButonu.toolTip = "Ana Sayfa (⌘⇧H)"
        addSubview(anaSayfaButonu)

        copButonu.isBordered = false
        copButonu.alignment = .left
        copButonu.font = .systemFont(ofSize: 13)
        copButonu.target = self
        copButonu.action = #selector(copKutusuTiklandi)
        addSubview(copButonu)

        aramaKutusu.wantsLayer = true
        aramaKutusu.layer?.cornerRadius = 7
        aramaKutusu.layer?.backgroundColor = aramaKutuRengi().cgColor
        addSubview(aramaKutusu)

        aramaIkonu.image = renklendirilmisSembol("magnifyingglass", renk: kMetinRenk.withAlphaComponent(0.65), boyut: 12)
        aramaIkonu.imageScaling = .scaleProportionallyDown
        aramaKutusu.addSubview(aramaIkonu)

        aramaAlani.delegate = self
        aramaAlani.font = NSFont.systemFont(ofSize: 12)
        aramaAlani.isBezeled = false
        aramaAlani.isBordered = false
        aramaAlani.drawsBackground = false
        aramaAlani.focusRingType = .none
        aramaAlani.textColor = kMetinRenk
        aramaAlani.usesSingleLineMode = true
        aramaAlani.lineBreakMode = .byTruncatingTail
        aramaAlani.placeholderAttributedString = NSAttributedString(
            string: "Notlarda ara...",
            attributes: [.foregroundColor: kMetinRenk.withAlphaComponent(0.45), .font: NSFont.systemFont(ofSize: 12)]
        )
        aramaKutusu.addSubview(aramaAlani)

        aramaTemizleButonu.image = renklendirilmisSembol("xmark.circle.fill", renk: kMetinRenk.withAlphaComponent(0.55), boyut: 13)
        aramaTemizleButonu.isBordered = false
        aramaTemizleButonu.imageScaling = .scaleProportionallyDown
        aramaTemizleButonu.target = self
        aramaTemizleButonu.action = #selector(aramaTemizleTiklandi)
        aramaTemizleButonu.isHidden = true
        aramaKutusu.addSubview(aramaTemizleButonu)

        let sutun = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("NotSutunu"))
        sutun.width = max(gKenarPanelGenislik - 8, 60)
        tablo.addTableColumn(sutun)
        tablo.outlineTableColumn = sutun
        tablo.headerView = nil
        tablo.backgroundColor = .clear
        tablo.rowHeight = 26
        tablo.dataSource = self
        tablo.delegate = self
        tablo.selectionHighlightStyle = .regular
        tablo.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        tablo.intercellSpacing = NSSize(width: 0, height: 2)
        tablo.indentationPerLevel = 13
        tablo.indentationMarkerFollowsCell = true
        tablo.autoresizesOutlineColumn = false
        tablo.target = self
        tablo.doubleAction = #selector(cifteTiklandi)
        tablo.tiklamaGeldi = { [weak self] sayi, satir in self?.agacTiklandi(sayi, satir: satir) ?? false }
        ucluTiklamaIzleyicisi = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { [weak self] olay in
            guard let self, self.adAlanindaUcuncuTiklama(olay) else { return olay }
            return nil
        }
        // Sayfaları sürükleyerek başka sayfanın altına taşıma (bkz. KenarPaneli+SurukleBirak).
        tablo.registerForDraggedTypes([kSayfaSurukleTipi])
        tablo.setDraggingSourceOperationMask(.move, forLocal: true)
        tablo.draggingDestinationFeedbackStyle = .regular

        sayfaBaglantilari.sonAcilanlarDegisti = { [weak self] in self?.kisaYollariPlanla() }

        let sagTikMenusu = NSMenu()
        let altSayfaOgesi = NSMenuItem(title: "Alt Sayfa Ekle", action: #selector(altSayfaEkleTiklandi), keyEquivalent: "")
        altSayfaOgesi.target = self
        sagTikMenusu.addItem(altSayfaOgesi)
        let kardesSayfaOgesi = NSMenuItem(title: "Yanına Sayfa Ekle", action: #selector(kardesSayfaEkleTiklandi), keyEquivalent: "")
        kardesSayfaOgesi.target = self
        sagTikMenusu.addItem(kardesSayfaOgesi)
        let sabitleOgesi = NSMenuItem(title: "📌 Sabitle", action: #selector(sabitleTiklandi), keyEquivalent: "")
        sabitleOgesi.target = self
        sagTikMenusu.addItem(sabitleOgesi)
        sagTikMenusu.addItem(NSMenuItem.separator())
        let yenidenAdlandirOgesi = NSMenuItem(title: "Yeniden Adlandır", action: #selector(yenidenAdlandirTiklandi), keyEquivalent: "")
        yenidenAdlandirOgesi.target = self
        sagTikMenusu.addItem(yenidenAdlandirOgesi)
        let silOgesi = NSMenuItem(title: "Sil", action: #selector(silTiklandi), keyEquivalent: "")
        silOgesi.target = self
        sagTikMenusu.addItem(silOgesi)
        let donusturOgesi = NSMenuItem(title: "Sayfa Klasörüne Dönüştür", action: #selector(klasoreDonusturTiklandi), keyEquivalent: "")
        donusturOgesi.target = self
        sagTikMenusu.addItem(NSMenuItem.separator())
        sagTikMenusu.addItem(donusturOgesi)
        sagTikMenusu.delegate = self
        tablo.menu = sagTikMenusu

        kaydirmaGorunumu.documentView = tablo
        kaydirmaGorunumu.hasVerticalScroller = true
        kaydirmaGorunumu.kagitKaydiriciKullan()
        kaydirmaGorunumu.drawsBackground = false
        kaydirmaGorunumu.borderType = .noBorder
        addSubview(kaydirmaGorunumu)
        // Fare takılınca çubuk görünür alanı daraltır; panel boyutu değişmediği için layout çalışmaz.
        NotificationCenter.default.addObserver(self, selector: #selector(kaydirmaStiliDegisti),
                                               name: NSScroller.preferredScrollerStyleDidChangeNotification, object: nil)

        baslikCubuguKur()
        puntoCubuguKur()
    }

    /// Punto çubuğunun üstündeki başlık düzeyi kısayolları: B1 / B2 / B3 / Aa
    private func baslikCubuguKur() {
        baslikCubugu.wantsLayer = true
        baslikCubugu.layer?.cornerRadius = 7
        baslikCubugu.layer?.backgroundColor = aramaKutuRengi().cgColor
        addSubview(baslikCubugu)

        let tanimlar: [(String, Int, String)] = [
            ("B1", 1, "En büyük başlık (satır başında /1 + boşluk)"),
            ("B2", 2, "Alt başlık (/2 + boşluk)"),
            ("B3", 3, "Küçük başlık (/3 + boşluk)"),
            ("Aa", 0, "Normal metin (/0 + boşluk)")
        ]
        for (yazi, seviye, ipucu) in tanimlar {
            let buton = NSButton()
            buton.title = yazi
            buton.isBordered = false
            buton.bezelStyle = .inline
            buton.refusesFirstResponder = true
            buton.toolTip = ipucu
            buton.tag = seviye
            buton.attributedTitle = NSAttributedString(
                string: yazi,
                attributes: [.foregroundColor: kMetinRenk.withAlphaComponent(0.7),
                             .font: NSFont.systemFont(ofSize: 11.5, weight: seviye == 0 ? .regular : .semibold)]
            )
            buton.target = self
            buton.action = #selector(baslikButonunaTiklandi(_:))
            baslikCubugu.addSubview(buton)
            baslikButonlari.append(buton)
        }
    }

    @objc private func baslikButonunaTiklandi(_ gonderen: NSButton) {
        baslikSeviyesiIstendi?(gonderen.tag)
    }

    /// Panelin altındaki punto kısayolu: A-  /  14 pt  /  A+
    private func puntoCubuguKur() {
        puntoCubugu.wantsLayer = true
        puntoCubugu.layer?.cornerRadius = 7
        puntoCubugu.layer?.backgroundColor = aramaKutuRengi().cgColor
        addSubview(puntoCubugu)

        puntoAzaltButonu.title = "A−"
        puntoAzaltButonu.toolTip = "Seçili yazının puntosunu küçült (⌘−)"
        puntoArttirButonu.title = "A+"
        puntoArttirButonu.toolTip = "Seçili yazının puntosunu büyüt (⌘*)"

        for (buton, puntoBoyutu) in [(puntoAzaltButonu, CGFloat(11)), (puntoArttirButonu, CGFloat(13))] {
            buton.isBordered = false
            buton.bezelStyle = .inline
            buton.refusesFirstResponder = true   // Odak, yazı alanından kaçmasın.
            buton.font = NSFont.systemFont(ofSize: puntoBoyutu, weight: .semibold)
            buton.contentTintColor = temaSimgeRengi()
            buton.attributedTitle = NSAttributedString(
                string: buton.title,
                attributes: [.foregroundColor: kMetinRenk.withAlphaComponent(0.7),
                             .font: NSFont.systemFont(ofSize: puntoBoyutu, weight: .semibold)]
            )
            buton.target = self
            puntoCubugu.addSubview(buton)
        }
        puntoAzaltButonu.action = #selector(puntoAzaltTiklandi)
        puntoArttirButonu.action = #selector(puntoArttirTiklandi)

        puntoEtiketi.font = NSFont.systemFont(ofSize: 11.5)
        puntoEtiketi.textColor = kMetinRenk.withAlphaComponent(0.6)
        puntoEtiketi.alignment = .center
        puntoCubugu.addSubview(puntoEtiketi)

        puntoyuGoster(gYaziBoyutu)
    }

    /// Punto göstergesini günceller (imlecin bulunduğu ya da seçili metnin puntosu).
    func puntoyuGoster(_ boyut: CGFloat) {
        gosterilecekPunto = boyut
        guard gorunumGuncellemeleriEtkin else { return }
        let yazi = "\(boyutMetni(boyut)) pt"
        if puntoEtiketi.stringValue != yazi { puntoEtiketi.stringValue = yazi }
    }

    @objc private func puntoAzaltTiklandi() { puntoDegistirIstendi?(-1) }
    @objc private func puntoArttirTiklandi() { puntoDegistirIstendi?(1) }

    @objc private func anaSayfaTiklandi() { anaSayfaIstendi?() }

    deinit {
        if let ucluTiklamaIzleyicisi { NSEvent.removeMonitor(ucluTiklamaIzleyicisi) }
    }

    required init?(coder: NSCoder) { fatalError() }

    /// Panelin ortasında duran "Ana Sayfa" başlığı.
    private func anaSayfaBasligi() -> NSAttributedString {
        let paragraf = NSMutableParagraphStyle()
        paragraf.alignment = .center
        return NSAttributedString(string: "🏠 Ana Sayfa", attributes: [
            .font: NSFont.systemFont(ofSize: 13, weight: .semibold), .foregroundColor: kMetinRenk, .paragraphStyle: paragraf])
    }

    func temayiUygula() {
        layer?.backgroundColor = aktifTema.kenarPanel.cgColor
        aramaKutusu.layer?.backgroundColor = aramaKutuRengi().cgColor
        baslikCubugu.layer?.backgroundColor = aramaKutuRengi().cgColor
        puntoCubugu.layer?.backgroundColor = aramaKutuRengi().cgColor
        anaSayfaButonu.attributedTitle = anaSayfaBasligi()
        copButonu.contentTintColor = kMetinRenk
        aramaIkonu.image = renklendirilmisSembol("magnifyingglass", renk: kMetinRenk.withAlphaComponent(0.65), boyut: 12)
        aramaTemizleButonu.image = renklendirilmisSembol("xmark.circle.fill", renk: kMetinRenk.withAlphaComponent(0.55), boyut: 13)
        aramaAlani.textColor = kMetinRenk
        aramaAlani.placeholderAttributedString = NSAttributedString(
            string: "Notlarda ara...",
            attributes: [.foregroundColor: kMetinRenk.withAlphaComponent(0.45), .font: NSFont.systemFont(ofSize: 12)])
        for buton in baslikButonlari {
            buton.attributedTitle = NSAttributedString(
                string: buton.title,
                attributes: [.foregroundColor: kMetinRenk.withAlphaComponent(0.7),
                             .font: NSFont.systemFont(ofSize: 11.5, weight: buton.tag == 0 ? .regular : .semibold)])
        }
        for (buton, puntoBoyutu) in [(puntoAzaltButonu, CGFloat(11)), (puntoArttirButonu, CGFloat(13))] {
            buton.contentTintColor = temaSimgeRengi()
            buton.attributedTitle = NSAttributedString(
                string: buton.title,
                attributes: [.foregroundColor: kMetinRenk.withAlphaComponent(0.7),
                             .font: NSFont.systemFont(ofSize: puntoBoyutu, weight: .semibold)])
        }
        puntoEtiketi.textColor = kMetinRenk.withAlphaComponent(0.6)
        guard gorunumGuncellemeleriEtkin else {
            temaGuncellemesiBekliyor = true
            return
        }
        temaGuncellemesiBekliyor = false
        // Salt renk değişiminde ağacı yeniden yükleme: seçim/açık dallar ve
        // kullanıcı düzenlemesi korunur. Yeni hücreler zaten güncel renkle kurulur.
        for satirIndex in 0..<tablo.numberOfRows {
            (tablo.rowView(atRow: satirIndex, makeIfNecessary: false) as? NotSatirGorunumu)?.temayiUygula()
            for sutun in 0..<tablo.numberOfColumns {
                let gorunum = tablo.view(atColumn: sutun, row: satirIndex, makeIfNecessary: false)
                if let hucre = gorunum as? NSTableCellView, let dugum = tablo.item(atRow: satirIndex) as? AgacDugumu {
                    notHucresininTemasiniUygula(hucre, dugum: dugum)
                } else if let baslik = gorunum as? NSTextField {
                    baslik.textColor = kMetinRenk.withAlphaComponent(0.6)
                }
            }
        }
    }

    override func layout() {
        super.layout()
        // Kayma yalnızca origin'i değiştirir; outline sütunlarını yeniden boyutlama.
        guard !isHidden, sonYerlesimBoyutu != bounds.size else { return }
        sonYerlesimBoyutu = bounds.size
        let aramaAlaniYuksekligi: CGFloat = 24
        let ustBosluk: CGFloat = 8
        anaSayfaButonu.frame = NSRect(x: 8, y: bounds.height - 34, width: max(0, bounds.width - 16), height: 26)
        aramaKutusu.frame = NSRect(x: 8, y: bounds.height - 34 - aramaAlaniYuksekligi - ustBosluk, width: bounds.width - 16, height: aramaAlaniYuksekligi)

        let ikonBoyutu: CGFloat = 13
        aramaIkonu.frame = NSRect(x: 6, y: (aramaAlaniYuksekligi - ikonBoyutu) / 2, width: ikonBoyutu, height: ikonBoyutu)

        let temizleBoyutu: CGFloat = 14
        aramaTemizleButonu.frame = NSRect(x: aramaKutusu.bounds.width - temizleBoyutu - 6, y: (aramaAlaniYuksekligi - temizleBoyutu) / 2, width: temizleBoyutu, height: temizleBoyutu)

        let alaniX = aramaIkonu.frame.maxX + 5
        let alaniGenislik = max(0, aramaTemizleButonu.frame.minX - 4 - alaniX)
        aramaAlani.frame = NSRect(x: alaniX, y: 3, width: alaniGenislik, height: aramaAlaniYuksekligi - 6)

        let puntoCubuguYuksekligi: CGFloat = 26
        let altBosluk: CGFloat = 8
        copButonu.frame = NSRect(x: 8, y: altBosluk, width: max(0, bounds.width - 16), height: 26)
        puntoCubugu.frame = NSRect(x: 8, y: copButonu.frame.maxY + 6, width: max(0, bounds.width - 16), height: puntoCubuguYuksekligi)

        let butonGenisligi: CGFloat = 30
        puntoAzaltButonu.frame = NSRect(x: 0, y: 0, width: butonGenisligi, height: puntoCubuguYuksekligi)
        puntoArttirButonu.frame = NSRect(x: puntoCubugu.bounds.width - butonGenisligi, y: 0, width: butonGenisligi, height: puntoCubuguYuksekligi)
        puntoEtiketi.frame = NSRect(x: butonGenisligi, y: (puntoCubuguYuksekligi - 14) / 2,
                                     width: max(0, puntoCubugu.bounds.width - butonGenisligi * 2), height: 14)

        let baslikCubuguYuksekligi: CGFloat = 24
        baslikCubugu.frame = NSRect(x: 8, y: puntoCubugu.frame.maxY + 6,
                                     width: max(0, bounds.width - 16), height: baslikCubuguYuksekligi)
        let dilimGenisligi = baslikCubugu.bounds.width / CGFloat(max(1, baslikButonlari.count))
        for (sira, buton) in baslikButonlari.enumerated() {
            buton.frame = NSRect(x: dilimGenisligi * CGFloat(sira), y: 0, width: dilimGenisligi, height: baslikCubuguYuksekligi)
        }

        let listeUstu = bounds.height - 34 - aramaAlaniYuksekligi - ustBosluk * 2
        let listeAlti = baslikCubugu.frame.maxY + altBosluk
        kaydirmaGorunumu.frame = NSRect(x: 0, y: listeAlti, width: bounds.width, height: max(0, listeUstu - listeAlti))
        // Satır görünür genişliği aşınca seçim kapsülü sağdan kırpılıyor, sayfa adı
        // satırda ortada durmuyordu. Sütun, kaydırma çubuğu payı düşülmüş genişliğe oturur.
        tablo.sizeLastColumnToFit()
    }

    /// Kaydırma görünümü stilini aynı bildirimde günceller; sütun ondan sonra sığdırılır.
    @objc private func kaydirmaStiliDegisti() {
        DispatchQueue.main.async { [weak self] in self?.tablo.sizeLastColumnToFit() }
    }

    /// Arama kutusuna odaklanma/odak kaybı durumunda rengi yumuşak geçişle koyulaştırır.
    private func aramaOdakDegisti(odakta: Bool) {
        let eskiRenk = aramaKutusu.layer?.backgroundColor
        let hedefRenk = odakta ? aramaOdakRengi() : aramaKutuRengi()
        guard gorunumGuncellemeleriEtkin else {
            aramaKutusu.layer?.removeAnimation(forKey: "arkaplanRengi")
            aramaKutusu.layer?.backgroundColor = hedefRenk.cgColor
            return
        }
        let animasyon = CABasicAnimation(keyPath: "backgroundColor")
        animasyon.fromValue = eskiRenk
        animasyon.toValue = hedefRenk.cgColor
        animasyon.duration = 0.18
        animasyon.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        aramaKutusu.layer?.add(animasyon, forKey: "arkaplanRengi")
        aramaKutusu.layer?.backgroundColor = hedefRenk.cgColor
    }

    /// Kapalı/geçişteki panelde satırları yeniden kurmak yerine son değişikliği bekletir.
    func gorunumGuncellemeleriniAyarla(_ etkin: Bool) {
        guard gorunumGuncellemeleriEtkin != etkin else { return }
        gorunumGuncellemeleriEtkin = etkin
        if etkin {
            bekleyenGuncellemeleriUygula()
            puntoyuGoster(gosterilecekPunto)
            if temaGuncellemesiBekliyor { temayiUygula() }
        } else {
            duraklatilanAcikNotURL = acikNotURL
            if aramaZamanlayicisi != nil { filtreGuncellemesiBekliyor = true }
            aramaZamanlayicisi?.invalidate()
            aramaZamanlayicisi = nil
            aramaKutusu.layer?.removeAnimation(forKey: "arkaplanRengi")
        }
    }

    func controlTextDidBeginEditing(_ obj: Notification) {
        if (obj.object as AnyObject?) === aramaAlani { aramaOdakDegisti(odakta: true) }
    }

    func controlTextDidEndEditing(_ obj: Notification) {
        if (obj.object as AnyObject?) === aramaAlani {
            aramaOdakDegisti(odakta: false)
            return
        }
        guard let alan = obj.object as? NSTextField else { return }
        adDuzenlemesiniBitir(alan)
    }

    /// Esc: değişiklikten vazgeç.
    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        guard control !== aramaAlani, commandSelector == #selector(NSResponder.cancelOperation(_:)) else { return false }
        adDuzenlemesiIptal = true
        window?.makeFirstResponder(tablo)
        return true
    }
}
