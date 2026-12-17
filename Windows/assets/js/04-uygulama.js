'use strict';

/* ==========================================================================
   Uygulama: sayfalar, paneller, komutlar, kısayollar, başlangıç
   ========================================================================== */

/* ------------------------------ görünüm modu ----------------------------- */

function modAyarla(mod) {
  durum.mod = mod;
  const ana = mod === 'ana';
  anaSayfaKutu.classList.toggle('gizli', !ana);
  editorSar.classList.toggle('gizli', ana);
  $('#sayfaSecenek').classList.toggle('gizli', ana);
  altBilgi.classList.toggle('gizli', ana);
  if (ana) {
    icindekiler.classList.add('gizli');
    anaSayfaSaatiBaslat();
  } else {
    anaSayfaSaatiDurdur();
    icindekilerCiz();
  }
  agacCiz();
}

async function anaSayfayaDon() {
  await kaydetVeDevam();
  durum.aktifId = null;
  durum.sayfa = null;
  durum.bloklar = [];
  durum.ustbilgi = {};
  durum.geri = [];
  durum.ileri = [];
  durum.kirli = false;
  try { bulKapat(); } catch (_) {}
  try { onerileriKapat(); } catch (_) {}
  modAyarla('ana');
  anaSayfaCiz();
  basligiGuncelle();
  altBilgiGuncelle();
  await agaciYenile(true);
}

function sayfaGorunumuUygula() {
  const tam = durum.ustbilgi.genislik === 'tam';
  const kucuk = durum.ustbilgi.yazi === 'kucuk';
  editor.classList.toggle('tamGenislik', tam);
  editor.classList.toggle('kucukYazi', kucuk);
}

function basligiGuncelle() {
  const adEl = $('#notAdi');
  const yolEl = $('#yol');
  yolEl.innerHTML = '';
  if (durum.mod === 'ana' || !durum.sayfa) {
    adEl.textContent = 'Ana Sayfa';
    adEl.classList.remove('gizli');
    yolEl.classList.add('gizli');
    return;
  }
  const zincir = durum.sayfa.zincir || [];
  if (!zincir.length) {
    adEl.textContent = durum.sayfa.ad || 'Not';
    adEl.classList.remove('gizli');
    yolEl.classList.add('gizli');
    return;
  }
  adEl.classList.add('gizli');
  yolEl.classList.remove('gizli');
  const ev = document.createElement('button');
  ev.type = 'button';
  ev.textContent = '⌂';
  ev.title = 'Ana Sayfa';
  ev.addEventListener('click', () => anaSayfayaDon().catch(hataGoster));
  yolEl.appendChild(ev);
  zincir.forEach((parca, i) => {
    const ayrac = document.createElement('span');
    ayrac.textContent = '›';
    yolEl.appendChild(ayrac);
    const dugme = document.createElement('button');
    dugme.type = 'button';
    dugme.textContent = parca.ad;
    dugme.title = parca.ad;
    if (i === zincir.length - 1) {
      // Sunucu açık sayfayı da zincire ekler; son öğe tıklanabilir değil.
      dugme.disabled = true;
      dugme.style.fontWeight = '400';
    } else {
      dugme.addEventListener('click', () => sayfaAc(parca.id).catch(hataGoster));
    }
    yolEl.appendChild(dugme);
  });
}

/* ------------------------------ sayfa açma ------------------------------- */

function klasorAtalariniAc(id) {
  const parcalar = id.split('/');
  parcalar.pop();
  let birikim = '';
  for (const parca of parcalar) {
    birikim = birikim ? `${birikim}/${parca}` : parca;
    durum.acikKlasorler.add(birikim);
  }
}

// A sayfası açılırken B'ye tıklanırsa A'nın yanıtı geç geldiğinde durum
// geriye dönmesin diye her açılış bir belirteçle iptal edilir.
let sayfaAcSayaci = 0;

async function sayfaAc(id, { kaydetOnce = true } = {}) {
  if (!id) return;
  id = kimlikCoz(id);
  const belirtec = ++sayfaAcSayaci;
  if (kaydetOnce && durum.kirli) await kaydetVeDevam();
  if (belirtec !== sayfaAcSayaci) return;
  // Bekleyen kayıt bu sayfanın kimliğini değiştirmiş olabilir.
  id = kimlikCoz(id);
  if (durum.aktifId === id && durum.mod === 'not' && !durum.kirli) {
    modAyarla('not');
    return;
  }
  try {
    const veri = await cagir('sayfa', { id });
    if (belirtec !== sayfaAcSayaci) return;
    if (veri.id && veri.id !== id) id = veri.id;
    durum.sayfa = veri;
    durum.aktifId = id;
    durum.ustbilgi = {
      genislik: (veri.ustbilgi && veri.ustbilgi.genislik) || '',
      yazi: (veri.ustbilgi && veri.ustbilgi.yazi) || ''
    };
    durum.bloklar = markdownBloklara(veri.govde || '');
    if (!durum.bloklar.length) durum.bloklar = [bosBlok()];
    else if (durum.bloklar.length === 1 && durum.bloklar[0].t === 'h' && durum.bloklar[0].seviye === 1
      && duzMetin(durum.bloklar[0].html).trim() === veri.ad) {
      // İlk başlık sayfa adıyla aynıysa yine gösterilir; macOS da başlığı içerikte tutar.
    }
    durum.kirli = false;
    durum.geri = [];
    durum.ileri = [];
    durum.geriBaglantilar = [];
    klasorAtalariniAc(id);

    modAyarla('not');
    editorCiz(false);
    sayfaGorunumuUygula();
    basligiGuncelle();
    altBilgiGuncelle();
    icindekilerCiz();
    geriBaglantilariYukle();
    durum.sonAcilanlar = [{ id, ad: veri.ad, yol: veri.klasor, tarih: Date.now() }]
      .concat(durum.sonAcilanlar.filter((s) => s.id !== id))
      .slice(0, 8);
    agacCiz();
    agaciYenile(true).catch(() => {});
    if (bulKutusu) bulKapat();
  } catch (hata) {
    if (belirtec !== sayfaAcSayaci) return;
    hataGoster(hata);
    await agaciYenile(true).catch(() => {});
  }
}

/**
 * Ad/klasör değişince sayfanın yol haritasını yeniler; açık metni ve geri alma
 * yığınını korur. Görsel URL'leri artık mevcut klasöre göre çözüldüğü için
 * yeniden çizim veya HTML dışa aktarma eski yola başvurmaz.
 */
/**
 * Sayfa dışarıda değiştiğinde (kullanıcı düzenlemesi yokken) diskten yeniden yükler.
 */
async function sayfaDisaridanYenile(id) {
  if (!id || durum.aktifId !== id) return null;
  try {
    const veri = await cagir('sayfa', { id });
    if (durum.aktifId !== id) return null;
    const eskiGovde = durum.sayfa ? (durum.sayfa.govde || '') : '';
    const yeniGovde = veri.govde || '';
    const ayni = yeniGovde === eskiGovde
      && ((veri.ustbilgi && veri.ustbilgi.genislik) || '') === (durum.ustbilgi.genislik || '')
      && ((veri.ustbilgi && veri.ustbilgi.yazi) || '') === (durum.ustbilgi.yazi || '');
    durum.sayfa = veri;
    if (ayni) return veri;
    durum.ustbilgi = {
      genislik: (veri.ustbilgi && veri.ustbilgi.genislik) || '',
      yazi: (veri.ustbilgi && veri.ustbilgi.yazi) || ''
    };
    durum.bloklar = markdownBloklara(yeniGovde);
    if (!durum.bloklar.length) durum.bloklar = [bosBlok()];
    durum.kirli = false;
    durum.geri = [];
    durum.ileri = [];
    editorCiz(false);
    sayfaGorunumuUygula();
    basligiGuncelle();
    altBilgiGuncelle();
    icindekilerCiz();
    geriBaglantilariYukle();
    return veri;
  } catch (hata) {
    hataGoster(hata);
    return null;
  }
}

async function sayfaUstverisiniYenile(id, { yenidenCiz = true } = {}) {
  if (!id) return null;
  try {
    const veri = await cagir('sayfa', { id });
    if (durum.aktifId !== id) return veri;
    const bloklar = durum.bloklar;
    const kirli = durum.kirli;
    const geri = durum.geri;
    const ileri = durum.ileri;
    const surumSayaci = durum.surumSayaci;
    durum.sayfa = veri;
    durum.ustbilgi = {
      genislik: (veri.ustbilgi && veri.ustbilgi.genislik) || '',
      yazi: (veri.ustbilgi && veri.ustbilgi.yazi) || ''
    };
    durum.bloklar = bloklar;
    durum.kirli = kirli;
    durum.geri = geri;
    durum.ileri = ileri;
    durum.surumSayaci = surumSayaci;
    if (yenidenCiz) {
      editorCiz(false);
      sayfaGorunumuUygula();
      basligiGuncelle();
      altBilgiGuncelle();
      icindekilerCiz();
    }
    return veri;
  } catch (hata) {
    hataGoster(hata);
    return null;
  }
}

function sayfaBaglantisiniAc(hedef) {
  if (!hedef) return;
  const temiz = hedef.replace(/^\.\//, '');
  const sonAd = temiz.split('/').pop();
  // Yol nitelikli bağlantılarda aynı adlı sayfalardan doğru olanı seç.
  const bulunan = (temiz.includes('/') ? durum.sayfaListesi.find((s) => s.yol === temiz) : null)
    || durum.sayfaListesi.find((s) => s.ad === temiz)
    || durum.sayfaListesi.find((s) => s.yol === temiz)
    || durum.sayfaListesi.find((s) => s.ad === sonAd);
  if (bulunan) {
    sayfaAc(bulunan.id).catch(hataGoster);
    return;
  }
  onaySor('Sayfa bulunamadı', `“${hedef}” adlı sayfa yok. Oluşturulsun mu?`, 'Oluştur').then((evet) => {
    if (!evet) return;
    const parcalar = temiz.split('/');
    const ad = parcalar.pop();
    cagir('yeni', { ustKlasor: parcalar.join('/') || null, ad, markdown: '' })
      .then(async (r) => { await agaciYenile(true); await sayfaAc(r.id); })
      .catch(hataGoster);
  });
}

/* ------------------------------ ağaç tazele ------------------------------ */

let agacYenilemeSurumu = 0;
async function agaciYenile(sessiz = false) {
  const surum = ++agacYenilemeSurumu;
  try {
    const [veri, liste] = await Promise.all([
      cagir('icerikYenile', {}),
      cagir('sayfaListesi', {})
    ]);
    if (surum !== agacYenilemeSurumu) return;
    durum.agac = veri.agac || [];
    durum.sonAcilanlar = veri.sonAcilanlar || [];
    durum.favoriler = veri.favoriler || [];
    durum.cop = veri.cop || [];
    durum.sayfaListesi = liste || [];
    agacCiz();
    if (durum.mod === 'ana') {
      anaSayfaCiz();
      anaSayfaSaatiBaslat();
    }
  } catch (hata) {
    if (!sessiz) hataGoster(hata);
  }
}

/* --------------------------- yeni sayfa / şablon ------------------------- */

async function yeniSayfa(ustKlasor) {
  await kaydetVeDevam();
  try {
    const r = await cagir('yeni', { ustKlasor: ustKlasor || null, ad: 'Yeni Sayfa', markdown: '' });
    await agaciYenile(true);
    await sayfaAc(r.id, { kaydetOnce: false });
    setTimeout(() => {
      const ilk = editor.querySelector('h1, .blokIcerik');
      if (ilk) hepsiniSec(ilk);
    }, 60);
  } catch (hata) {
    hataGoster(hata);
  }
}

function gunlukNot() {
  const tarih = new Date();
  const ad = tarih.toLocaleDateString('tr-TR', { day: '2-digit', month: '2-digit', year: 'numeric' });
  const mevcut = durum.sayfaListesi.find((s) => s.ad === ad && !s.yol);
  if (mevcut) {
    sayfaAc(mevcut.id).catch(hataGoster);
    return;
  }
  const baslik = tarih.toLocaleDateString('tr-TR', { day: 'numeric', month: 'long', year: 'numeric', weekday: 'long' });
  const markdown = `# ${ad}\n\n## ${baslik}\n\n- [ ] \n`;
  cagir('yeni', { ustKlasor: null, ad, markdown })
    .then(async (r) => { await agaciYenile(true); await sayfaAc(r.id); })
    .catch(hataGoster);
}

const SABLONLAR = [
  {
    ad: 'Boş not',
    markdown: ''
  },
  {
    ad: 'Toplantı notu',
    markdown: '## Katılımcılar\n\n- \n\n## Gündem\n\n1. \n\n## Kararlar\n\n- \n\n## Yapılacaklar\n\n- [ ] \n'
  },
  {
    ad: 'Proje planı',
    markdown: '## Amaç\n\n\n## Kapsam\n\n- \n\n## Adımlar\n\n- [ ] \n- [ ] \n\n## Notlar\n\n'
  },
  {
    ad: 'Yapılacaklar',
    markdown: '## Bugün\n\n- [ ] \n\n## Bu hafta\n\n- [ ] \n\n## Bekleyenler\n\n- [ ] \n'
  },
  {
    ad: 'Günlük',
    markdown: '## Neler oldu\n\n\n## İyi giden\n\n- \n\n## Yarın\n\n- [ ] \n'
  }
];

async function sablonSec() {
  const m = modalAc({ baslik: 'Şablondan yeni sayfa', dar: true });
  const liste = document.createElement('div');
  liste.className = 'sonucListesi';
  for (const sablon of SABLONLAR) {
    const satir = document.createElement('div');
    satir.className = 'sonucSatir';
    satir.innerHTML = `<span class="simge">${IKON.sayfa}</span><span class="ad">${kac(sablon.ad)}</span>`;
    satir.addEventListener('click', async () => {
      m.kapat();
      const ad = await metinSor('Sayfa adı', sablon.ad, 'Sayfa adı');
      if (ad == null || !ad.trim()) return;
      try {
        await kaydetVeDevam();
        const r = await cagir('yeni', { ustKlasor: null, ad: ad.trim(), markdown: sablon.markdown });
        await agaciYenile(true);
        await sayfaAc(r.id);
      } catch (hata) {
        hataGoster(hata);
      }
    });
    liste.appendChild(satir);
  }
  m.govde.appendChild(liste);
}

function altSayfaOlustur() {
  const ust = durum.sayfa ? durum.sayfa.klasor : null;
  yeniSayfa(ust).catch(hataGoster);
}

/* ------------------------------ sayfa işlemleri -------------------------- */

async function sabitle(id) {
  try {
    await cagir('sabitle', { id });
    await agaciYenile(true);
    toast('Sabitleme değişti');
  } catch (hata) {
    hataGoster(hata);
  }
}

async function sayfaSil(id, ad) {
  const evet = await onaySor('Çöp kutusuna taşı', `“${ad}” sayfası çöp kutusuna taşınsın mı?`, 'Taşı');
  if (!evet) return;
  try {
    const kimlik = kimlikCoz(id);
    await cagir('sil', { id: kimlik });
    kimlikKaldir(kimlik);
    await agaciYenile(true);
    // Silme yanıtı beklenirken başka sayfa açılmış olabilir.
    if (durum.aktifId === kimlik && durum.mod === 'not') await anaSayfayaDon();
    toast('Çöp kutusuna taşındı');
  } catch (hata) {
    hataGoster(hata);
  }
}

async function menteseDegistir(id, ekle) {
  try {
    const r = await cagir('mentese', { id, ekle });
    durum.favoriler = r.favoriler || [];
    agacCiz();
    toast(ekle ? 'Favorilere eklendi' : 'Favorilerden çıkarıldı');
    await agaciYenile(true);
  } catch (hata) {
    hataGoster(hata);
  }
}

async function sayfaYenidenAdlandir() {
  if (!durum.aktifId || !durum.sayfa) return;
  // Diyalog ve kayıt beklerken aktif sayfa değişebilir; işlem başlangıcı sabitlenir.
  const id = durum.aktifId;
  const eskiAd = durum.sayfa.ad;
  const yeni = await metinSor('Yeniden adlandır', eskiAd, 'Yeni sayfa adı', 'Yeniden adlandır');
  if (yeni == null || !yeni.trim() || yeni.trim() === eskiAd) return;
  try {
    const kayit = await kaydetVeDevam();
    if (kayit && kayit.ok === false) return;
    const gecerliId = kimlikCoz(id);
    const r = await cagir('yenidenAdlandir', { id: gecerliId, ad: yeni.trim() });
    await agaciYenile(true);
    // Kullanıcı başka sayfaya geçtiyse o sayfayı geri getirme.
    if (durum.aktifId === gecerliId) await sayfaAc(r.id, { kaydetOnce: false });
    toast('Yeniden adlandırıldı');
  } catch (hata) {
    hataGoster(hata);
  }
}

/* ------------------------------ sayfa seçenekleri ------------------------ */

function sayfaSecenekMenusu(x, y) {
  if (!durum.aktifId) return;
  const tam = durum.ustbilgi.genislik === 'tam';
  const kucuk = durum.ustbilgi.yazi === 'kucuk';
  const favori = durum.favoriler.includes(durum.aktifId);
  const sabit = (() => {
    let bulundu = false;
    const gez = (dugumler) => {
      for (const d of dugumler) {
        if (d.id === durum.aktifId && d.sabit) bulundu = true;
        if (d.cocuklar) gez(d.cocuklar);
      }
    };
    gez(durum.agac);
    return bulundu;
  })();

  menuAc(x, y, [
    { baslik: 'Görünüm' },
    { ad: 'Tam genişlik', isaret: tam ? '\u2713' : '', eylem: () => {
      durum.ustbilgi.genislik = tam ? '' : 'tam';
      sayfaGorunumuUygula();
      degisiklik();
      kaydet().catch(hataGoster);
    } },
    { ad: 'Küçük yazı', isaret: kucuk ? '\u2713' : '', eylem: () => {
      durum.ustbilgi.yazi = kucuk ? '' : 'kucuk';
      sayfaGorunumuUygula();
      degisiklik();
      kaydet().catch(hataGoster);
    } },
    { ayrac: true },
    { ad: 'Yeniden adlandır…', eylem: () => sayfaYenidenAdlandir().catch(hataGoster) },
    { ad: 'Alt sayfa oluştur', eylem: () => altSayfaOlustur() },
    { ad: sabit ? 'Sabitlemeyi kaldır' : 'Sabitle', isaret: sabit ? '\u2713' : '', eylem: () => sabitle(durum.aktifId) },
    { ad: favori ? 'Favorilerden çıkar' : 'Favorilere ekle', isaret: favori ? '\u2713' : '', eylem: () => menteseDegistir(durum.aktifId, !favori) },
    { ayrac: true },
    { ad: 'Sayfa geçmişi…', kisa: 'Ctrl+Alt+Y', eylem: () => sayfaGecmisi().catch(hataGoster) },
    { ad: 'Çöp kutusuna taşı', eylem: () => sayfaSil(durum.aktifId, durum.sayfa.ad).catch(hataGoster) },
    { ad: 'Klasörde göster', eylem: () => cagir('klasorAc', {}).catch(hataGoster) },
    { ayrac: true },
    { ad: 'PDF olarak dışa aktar', kisa: 'Ctrl+Shift+E', eylem: () => disaAktar('pdf') },
    { ad: 'HTML olarak dışa aktar', eylem: () => disaAktar('html') },
    { ad: 'Markdown olarak dışa aktar', eylem: () => disaAktar('md') },
    { ad: 'Markdown olarak kopyala', eylem: () => {
      navigator.clipboard.writeText(bloklariMarkdown(durum.bloklar))
        .then(() => toast('Markdown kopyalandı')).catch(hataGoster);
    } },
    { ayrac: true },
    { ad: `Tema: ${temaListesi()[durum.tema].ad}`, eylem: () => temaDegistir(durum.tema + 1) },
    { ayrac: true },
    { ad: 'Açılışta Ana Sayfa', isaret: durum.ayarlar.acilistaAnaSayfa !== false ? '\u2713' : '', eylem: () => {
      const yeni = durum.ayarlar.acilistaAnaSayfa === false;
      durum.ayarlar.acilistaAnaSayfa = yeni;
      cagir('ayarYaz', { anahtar: 'acilistaAnaSayfa', deger: yeni }).catch(hataGoster);
      toast(yeni ? 'Açılışta Ana Sayfa açık' : 'Açılışta Ana Sayfa kapalı');
    } }
  ]);
}

/* ------------------------------ dışa aktarma ----------------------------- */

function dosyaAdi(uzanti) {
  const ad = (durum.sayfa && durum.sayfa.ad) || 'Not';
  const temiz = ad.replace(/[\\/:*?"<>|]/g, '-');
  return `${temiz}.${uzanti}`;
}

async function htmlAktarimiUret() {
  const tema = temaListesi()[durum.tema];
  const govde = await bloklariHtml(durum.bloklar);
  const baglantiRengi = durum.koyuTema ? '#8fb8eb' : '#2e5e80';
  return `<!doctype html>
<html lang="tr"><head><meta charset="utf-8"><title>${kac(durum.sayfa ? durum.sayfa.ad : 'Not')}</title>
<style>
body{margin:0;background:${rgbYazi(tema.arka)};color:${rgbYazi(tema.metin)};font-family:"Segoe UI",system-ui,sans-serif;line-height:1.62}
article{max-width:760px;margin:0 auto;padding:40px 24px}
h1{font-size:1.75em}h2{font-size:1.4em}h3{font-size:1.15em}
blockquote{border-left:3px solid rgba(128,128,128,.5);margin:8px 0;padding:2px 14px}
pre{background:rgba(128,128,128,.13);padding:12px;border-radius:8px;overflow:auto}
code{font-family:Consolas,monospace}img{max-width:100%}table{border-collapse:collapse;width:100%}
td,th{border:1px solid rgba(128,128,128,.5);padding:5px 9px;text-align:left}
mark{background:rgba(230,190,40,.4)}a{color:${baglantiRengi}}
.uyari{border:1px solid;border-radius:8px;padding:8px 12px;margin:8px 0}
.uyari-baslik{font-size:11px;font-weight:700;text-transform:uppercase;margin-bottom:2px}
.gorev{opacity:.9}
</style></head><body><article>${govde}</article></body></html>`;
}

async function disaAktar(tur) {
  if (tur === 'pdf') {
    document.body.classList.add('yazdirma');
    setTimeout(() => {
      window.print();
      setTimeout(() => document.body.classList.remove('yazdirma'), 600);
    }, 60);
    return null;
  }
  if (tur === 'md') {
    const metin = bloklariMarkdown(durum.bloklar);
    return cagir('disaAktar', {
      icerik: metin,
      onAd: dosyaAdi('md'),
      uzanti: 'md',
      gorseller: markdownGorselKaynaklari(metin)
    })
      .then((r) => { toast('Markdown kaydedildi'); return r; })
      .catch((hata) => { if (hata.message !== 'iptal') hataGoster(hata); return null; });
  }
  if (tur === 'html') {
    return cagir('disaAktar', { icerik: await htmlAktarimiUret(), onAd: dosyaAdi('html'), uzanti: 'html' })
      .then((r) => { toast('HTML kaydedildi'); return r; })
      .catch((hata) => { if (hata.message !== 'iptal') hataGoster(hata); return null; });
  }
  return null;
}

/* ------------------------------ hızlı bulucu ----------------------------- */

function hizliBulucu() {
  const m = modalAc({ baslik: 'Hızlı Sayfa Bulucu' });
  const girdi = document.createElement('input');
  girdi.className = 'alan';
  girdi.type = 'text';
  girdi.placeholder = 'Sayfa adı veya içerik…';
  girdi.spellcheck = false;
  const liste = document.createElement('div');
  liste.className = 'sonucListesi';
  m.govde.append(girdi, liste);

  let sonuclar = durum.sayfaListesi.slice(0, 40);
  let sira = 0;
  let aramaSurum = 0;

  const ciz = () => {
    liste.innerHTML = '';
    if (!sonuclar.length) {
      const bos = document.createElement('div');
      bos.className = 'bosMesaj';
      bos.textContent = 'Sonuç yok.';
      liste.appendChild(bos);
    }
    sonuclar.forEach((s, i) => {
      const satir = document.createElement('div');
      satir.className = 'sonucSatir' + (i === sira ? ' etkin' : '');
      const simge = document.createElement('span');
      simge.className = 'simge';
      simge.innerHTML = IKON.sayfa;
      const ad = document.createElement('span');
      ad.className = 'ad';
      ad.textContent = s.ad;
      const yol = document.createElement('span');
      yol.className = 'yol';
      yol.textContent = s.yol || '';
      satir.append(simge, ad, yol);
      satir.addEventListener('mousedown', (e) => e.preventDefault());
      satir.addEventListener('click', () => {
        m.kapat();
        sayfaAc(s.id).catch(hataGoster);
      });
      liste.appendChild(satir);
    });
    if (girdi.value.trim() && !sonuclar.length) {
      const satir = document.createElement('div');
      satir.className = 'sonucSatir etkin';
      satir.innerHTML = `<span class="simge">${IKON.arti}</span><span class="ad">“${kac(girdi.value.trim())}” sayfasını oluştur</span>`;
      satir.addEventListener('mousedown', (e) => e.preventDefault());
      satir.addEventListener('click', async () => {
        const ad = girdi.value.trim();
        m.kapat();
        try {
          const r = await cagir('yeni', { ustKlasor: null, ad, markdown: '' });
          await agaciYenile(true);
          await sayfaAc(r.id);
        } catch (hata) { hataGoster(hata); }
      });
      liste.appendChild(satir);
    }
  };

  const ara = async () => {
    bekle = null;
    const sorgu = girdi.value.trim();
    // Boş sorgu da önceki aramayı geçersiz kılar; aksi hâlde geciken yanıt
    // temizlenmiş girdiye rağmen eski sonuçları geri getirir.
    const benim = ++aramaSurum;
    if (!sorgu) {
      sonuclar = durum.sayfaListesi.slice(0, 40);
      sira = 0;
      ciz();
      return;
    }
    try {
      const veri = await cagir('ara', { sorgu, icerikDahil: true, sinir: 60 });
      if (benim !== aramaSurum) return;
      sonuclar = veri || [];
      sira = 0;
      ciz();
    } catch (hata) {
      hataGoster(hata);
    }
  };

  let bekle = null;
  girdi.addEventListener('input', () => {
    clearTimeout(bekle);
    bekle = setTimeout(ara, 140);
  });

  girdi.addEventListener('keydown', async (e) => {
    // Yazılan son metin için arama henüz gecikmede ise klavye eylemi önce
    // bekleyen aramayı işler; aksi hâlde eski sonuclar üzerinde gezinilir.
    if (bekle) {
      clearTimeout(bekle);
      await ara();
    }
    if (e.key === 'ArrowDown') {
      e.preventDefault();
      const adet = Math.max(1, sonuclar.length);
      sira = (sira + 1) % adet;
      ciz();
    } else if (e.key === 'ArrowUp') {
      e.preventDefault();
      const adet = Math.max(1, sonuclar.length);
      sira = (sira - 1 + adet) % adet;
      ciz();
    } else if (e.key === 'Enter') {
      e.preventDefault();
      const secili = sonuclar[sira];
      if (secili) { m.kapat(); sayfaAc(secili.id).catch(hataGoster); }
      else if (girdi.value.trim()) {
        const ad = girdi.value.trim();
        m.kapat();
        cagir('yeni', { ustKlasor: null, ad, markdown: '' })
          .then(async (r) => { await agaciYenile(true); await sayfaAc(r.id); })
          .catch(hataGoster);
      }
    }
  });

  ciz();
}

/* ------------------------------ sayfa geçmişi ---------------------------- */

function ustbilgiAyir(metin) {
  const satirlar = String(metin || '').replace(/\r\n/g, '\n').split('\n');
  if (satirlar[0] !== '---') return String(metin || '');
  const kapanis = satirlar.findIndex((s, i) => i > 0 && s.trim() === '---');
  if (kapanis < 0) return String(metin || '');
  return satirlar.slice(kapanis + 1).join('\n');
}

async function sayfaGecmisi() {
  if (!durum.aktifId) return;
  await kaydetVeDevam();
  const id = durum.aktifId;
  let surumler;
  try {
    surumler = await cagir('gecmis', { id });
  } catch (hata) {
    hataGoster(hata);
    return;
  }
  const m = modalAc({ baslik: `Sayfa geçmişi — ${durum.sayfa.ad}`, genis: true });
  const govde = document.createElement('div');
  govde.className = 'gecmisGovde';
  const sol = document.createElement('div');
  sol.className = 'gecmisListe';
  const sag = document.createElement('div');
  sag.className = 'gecmisOnizleme';
  govde.append(sol, sag);
  m.govde.appendChild(govde);

  const bosMesaj = (kutu, metin) => {
    const el = document.createElement('div');
    el.className = 'bosMesaj';
    el.textContent = metin;
    kutu.appendChild(el);
  };

  // Geciken gecmisOku yanıtlarının önizlemeyi ve geri yükleme düğmesini
  // geçersiz kılmaması için her seçim/silme işlemi önceki isteği iptal eder.
  let secimBelirteci = 0;
  const listeCiz = (liste) => {
    sol.innerHTML = '';
    if (!liste || !liste.length) {
      bosMesaj(sol, 'Henüz sürüm yok. İlk değişiklikten sonra sürüm oluşur.');
      sag.innerHTML = '';
      return;
    }
    liste.forEach((s) => {
      const satir = document.createElement('div');
      satir.className = 'gecmisSatir';
      satir.dataset.id = s.id;
      const tarih = new Date(s.ms);
      const ad = document.createElement('span');
      ad.className = 'onizle';
      ad.textContent = tarih.toLocaleString('tr-TR', { day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit' });
      const sil = document.createElement('button');
      sil.className = 'miniDugme';
      sil.type = 'button';
      sil.textContent = 'Sil';
      sil.addEventListener('click', async (e) => {
        e.stopPropagation();
        secimBelirteci++;
        try {
          const r = await cagir('gecmisSil', { id, surum: s.id });
          listeCiz(r.gecmis || []);
          sag.innerHTML = '';
        } catch (hata) { hataGoster(hata); }
      });
      satir.append(ad, sil);
      satir.addEventListener('click', async () => {
        const benim = ++secimBelirteci;
        $$('.gecmisSatir', sol).forEach((x) => x.classList.remove('etkin'));
        satir.classList.add('etkin');
        try {
          const r = await cagir('gecmisOku', { id, surum: s.id });
          if (benim !== secimBelirteci || !satir.isConnected) return;
          const metin = ustbilgiAyir(r.govde);
          sag.innerHTML = '';
          const onizleme = document.createElement('div');
          onizleme.className = 'onizleme';
          onizleme.textContent = metin;
          const geri = document.createElement('button');
          geri.className = 'miniDugme vurgu';
          geri.type = 'button';
          geri.textContent = 'Bu sürümü geri yükle';
          geri.addEventListener('click', () => {
            anlikAl();
            durum.bloklar = markdownBloklara(metin);
            if (!durum.bloklar.length) durum.bloklar = [bosBlok()];
            m.kapat();
            editorCiz();
            degisiklik();
            kaydet().catch(hataGoster);
            icindekilerCiz();
            toast('Sürüm geri yüklendi');
          });
          sag.append(onizleme, geri);
        } catch (hata) { hataGoster(hata); }
      });
      sol.appendChild(satir);
    });
  };
  listeCiz(surumler);
}

/* -------------------------------- çöp kutusu ----------------------------- */

let copPaneli = null;

function copKapat() {
  if (copPaneli) {
    copPaneli.remove();
    copPaneli = null;
    window.removeEventListener('resize', copPaneliKonumla);
  }
}

/* Paneli pencere içinde tutar: dar pencerede genişliği küçültür,
   alt kenara yakınsa düğmenin üstüne doğru açar. */
function copPaneliKonumla() {
  if (!copPaneli) return;
  const dugme = $('#copDugme');
  if (!dugme) return;
  const k = dugme.getBoundingClientRect();
  const genislik = Math.max(180, Math.min(300, window.innerWidth - 16));
  copPaneli.style.width = `${genislik}px`;
  copPaneli.style.left = `${Math.max(8, Math.min(window.innerWidth - genislik - 8, k.left + 4))}px`;
  const yukseklik = copPaneli.offsetHeight || 0;
  let ust = k.top - yukseklik - 6;
  if (ust < 8) ust = k.bottom + 6;
  copPaneli.style.top = `${Math.max(8, Math.min(ust, window.innerHeight - yukseklik - 8))}px`;
}

async function copPaneliAc() {
  if (copPaneli) { copKapat(); return; }
  await copListesiniYenile();
  const kutu = document.createElement('div');
  kutu.className = 'copPanel';
  document.body.appendChild(kutu);
  copPaneli = kutu;
  copPaneliCiz();
  window.addEventListener('resize', copPaneliKonumla);
}

async function copListesiniYenile() {
  try {
    durum.cop = await cagir('copListesi', {});
  } catch (hata) {
    hataGoster(hata);
  }
}

function copPaneliCiz() {
  if (!copPaneli) return;
  copPaneli.innerHTML = '';
  const bas = document.createElement('div');
  bas.className = 'baslikSatir';
  const ad = document.createElement('span');
  ad.textContent = 'Çöp kutusu';
  const sayi = document.createElement('span');
  sayi.className = 'copDurum';
  sayi.textContent = durum.cop.length ? `${durum.cop.length} öğe · 30 gün saklanır` : '';
  const bosalt = document.createElement('button');
  bosalt.className = 'dugme';
  bosalt.type = 'button';
  bosalt.textContent = 'Çöpü boşalt';
  bosalt.disabled = !durum.cop.length;
  bosalt.addEventListener('click', async () => {
    if (!durum.cop.length) return;
    const evet = await onaySor('Çöp kutusu boşaltılsın mı?', 'Çöpteki tüm sayfalar kalıcı olarak silinecek. Bu işlem geri alınamaz.', 'Çöpü boşalt');
    if (!evet) return;
    try {
      const r = await cagir('copBosalt', {});
      durum.cop = r.cop || [];
      durum.idEsleri.clear();
      copPaneliCiz();
      toast('Çöp kutusu boşaltıldı');
    } catch (hata) { hataGoster(hata); }
  });
  bas.append(ad, sayi, bosalt);
  copPaneli.appendChild(bas);

  const liste = document.createElement('div');
  liste.className = 'liste';
  if (!durum.cop.length) {
    const bos = document.createElement('div');
    bos.className = 'bos';
    bos.textContent = 'Çöp kutusu boş';
    liste.appendChild(bos);
  }
  for (const oge of durum.cop) {
    const satir = document.createElement('div');
    satir.className = 'copSatir';
    const adEl = document.createElement('span');
    adEl.className = 'ad';
    adEl.textContent = oge.ad;
    adEl.title = oge.ozgunYol || oge.ad;
    const tarih = document.createElement('span');
    tarih.className = 'tarih';
    tarih.textContent = oge.gun > 0 ? `${oge.gun} gün önce` : 'bugün';
    const geri = document.createElement('button');
    geri.className = 'miniDugme';
    geri.type = 'button';
    geri.textContent = 'Geri';
    geri.addEventListener('click', async () => {
      try {
        const r = await cagir('copGeri', { zarf: oge.zarf });
        durum.cop = r.cop || [];
        if (r.agac) durum.agac = r.agac;
        copPaneliCiz();
        await agaciYenile(true);
        if (r.id) await sayfaAc(r.id);
        toast('Geri yüklendi');
      } catch (hata) { hataGoster(hata); }
    });
    const sil = document.createElement('button');
    sil.className = 'miniDugme';
    sil.type = 'button';
    sil.textContent = 'Sil';
    sil.addEventListener('click', async () => {
      try {
        const r = await cagir('copSil', { zarf: oge.zarf });
        durum.cop = r.cop || [];
        copPaneliCiz();
        agacCiz();
      } catch (hata) { hataGoster(hata); }
    });
    satir.append(adEl, tarih, geri, sil);
    liste.appendChild(satir);
  }
  copPaneli.appendChild(liste);
  copPaneliKonumla();
}

/* ------------------------------ kısayol listesi -------------------------- */

const KISAYOLLAR = [
  ['Ctrl+N', 'Yeni not'],
  ['Ctrl+S', 'Kaydet'],
  ['Ctrl+Shift+H', 'Ana Sayfa'],
  ['Ctrl+P', 'Hızlı Sayfa Bulucu'],
  ['Ctrl+F', 'Not içinde bul'],
  ['Ctrl+[ / ]', 'Önceki / sonraki not'],
  ['Ctrl+Alt+Y', 'Sayfa geçmişi'],
  ['Ctrl+Alt+S', 'Kenar panelini göster/gizle'],
  ['Ctrl+Alt+F', 'Tam Ekran'],
  ['Ctrl+Shift+T', 'Temayı değiştir'],
  ['Ctrl+Shift+E', 'PDF olarak dışa aktar'],
  ['Ctrl+Z / Ctrl+Y', 'Geri al / yinele'],
  ['Ctrl+B / Ctrl+I', 'Kalın / italik'],
  ['Ctrl+Shift+X', 'Üstü çizili'],
  ['Ctrl+E', 'Satır içi kod'],
  ['Ctrl+Alt+H', 'Vurgu'],
  ['Ctrl+K', 'Bağlantı'],
  ['Ctrl++ / Ctrl+-', 'Punto büyüt / küçült'],
  ['Ctrl+/', 'Kısayol listesi'],
  ['Ctrl+Alt+[ / ]', 'Bölümü katla / aç'],
  ['Tab / Shift+Tab', 'Liste girintisi'],
  ['/ (satır başında)', 'Blok menüsü'],
  ['[[', 'Sayfa bağlantısı'],
  ['← / → / ↑ / ↓', 'Önerilerde gezinme']
];

function kisayollarPenceresi() {
  const m = modalAc({ baslik: 'Klavye kısayolları', genis: true });
  const tablo = document.createElement('table');
  tablo.className = 'kisayolTablosu';
  const govde = document.createElement('tbody');
  for (const [kisa, islev] of KISAYOLLAR) {
    const tr = document.createElement('tr');
    const td1 = document.createElement('td');
    td1.textContent = kisa;
    const td2 = document.createElement('td');
    td2.textContent = islev;
    tr.append(td1, td2);
    govde.appendChild(tr);
  }
  tablo.appendChild(govde);
  m.govde.appendChild(tablo);
}

/* --------------------------------- kısayollar ---------------------------- */

function oncekiSonrakiNot(yon) {
  const id = durum.aktifId;
  if (!id) return;
  let liste = durum.sonAcilanlar.map((s) => s.id);
  if (!liste.includes(id)) liste = [id, ...liste];
  const sira = liste.indexOf(id);
  if (sira < 0) return;
  const hedef = liste[(sira + yon + liste.length) % liste.length];
  if (hedef && hedef !== id) sayfaAc(hedef).catch(hataGoster);
  else if (durum.sayfaListesi.length > 1) {
    const tum = durum.sayfaListesi.map((s) => s.id);
    const i = tum.indexOf(id);
    const h = tum[(i + yon + tum.length) % tum.length];
    if (h) sayfaAc(h).catch(hataGoster);
  }
}

function bolumuKatla(katla) {
  const aktif = document.activeElement && document.activeElement.closest
    ? document.activeElement.closest('.blok') : null;
  let idx = aktif ? Number(aktif.dataset.idx) : -1;
  if (katla) {
    if (idx < 0 || !durum.bloklar[idx]) return;
    durum.bloklar[idx].katli = true;
    durum.katliIdx = idx;
  } else {
    if (durum.katliIdx != null) idx = durum.katliIdx;
    if (idx < 0 || !durum.bloklar[idx]) return;
    delete durum.bloklar[idx].katli;
    durum.katliIdx = null;
    editorCiz();
    const blok = editor.children[idx];
    const el = blok && blok.querySelector('[contenteditable="true"]');
    if (el) el.focus();
    toast('Bölüm açıldı');
    return;
  }
  editorCiz();
  toast('Bölüm katlandı');
}

document.addEventListener('keydown', (e) => {
  if (e.defaultPrevented) return;
  const hedef = e.target;
  const yazilan = hedef && hedef.closest ? hedef.closest('input, textarea, [contenteditable="true"]') : null;
  const editorIcinde = yazilan && editor.contains(yazilan);

  if (e.key === 'Escape') {
    if (durum.slash || durum.baglanti) { onerileriKapat(); e.preventDefault(); return; }
    if ($('#menuKatman').classList.contains('acik')) { menuKapatEt(); e.preventDefault(); return; }
    if (copPaneli) { copKapat(); e.preventDefault(); return; }
    if (bulKutusu && bulKutusu.classList.contains('acik')) { bulKapat(); e.preventDefault(); return; }
    if (yazilan && !editorIcinde) { hedef.blur(); return; }
    if (durum.mod === 'not') {
      editor.focus();
    }
    return;
  }

  if (durum.aktifModal) return;

  const ctrl = e.ctrlKey || e.metaKey;
  if (!ctrl) return;
  const k = String(e.key).toLowerCase();

  if (yazilan && !editorIcinde) return;

  if (e.altKey && k === 's') {
    e.preventDefault();
    paneliDegistir();
    return;
  }
  if (e.altKey && k === 'y') {
    e.preventDefault();
    sayfaGecmisi().catch(hataGoster);
    return;
  }
  if (e.altKey && k === 'h') {
    e.preventDefault();
    if (editorIcinde) bicimle('vurgu');
    return;
  }
  if (e.altKey && k === 'f') {
    e.preventDefault();
    pencereGonder('tamEkran');
    return;
  }
  if (e.altKey && (k === '[' || k === ']')) {
    e.preventDefault();
    bolumuKatla(k === '[');
    return;
  }

  if (e.shiftKey && k === 'h') {
    e.preventDefault();
    anaSayfayaDon().catch(hataGoster);
    return;
  }
  if (e.shiftKey && k === 't') {
    e.preventDefault();
    temaDegistir(durum.tema + 1);
    return;
  }
  if (e.shiftKey && k === 'e') {
    e.preventDefault();
    if (durum.mod === 'not') disaAktar('pdf');
    return;
  }
  if (e.shiftKey && k === 'x') {
    e.preventDefault();
    if (editorIcinde) bicimle('ustuCizili');
    return;
  }

  if (k === 'n') { e.preventDefault(); yeniSayfa().catch(hataGoster); return; }
  if (k === 's') { e.preventDefault(); kaydet(true).catch(hataGoster); return; }
  if (k === 'p') { e.preventDefault(); hizliBulucu(); return; }
  if (k === 'f') { e.preventDefault(); if (durum.mod === 'not') bulCubuguAc(); return; }
  if (k === 'z' && !e.shiftKey) { e.preventDefault(); geriAl(); return; }
  if (k === 'y' || (k === 'z' && e.shiftKey)) { e.preventDefault(); ileriAl(); return; }
  if (k === '[') { e.preventDefault(); oncekiSonrakiNot(-1); return; }
  if (k === ']') { e.preventDefault(); oncekiSonrakiNot(1); return; }
  if (k === '/' || (k === '7' && e.shiftKey)) { e.preventDefault(); kisayollarPenceresi(); return; }

  if (editorIcinde) {
    if (k === 'b') { e.preventDefault(); bicimle('kalin'); return; }
    if (k === 'i') { e.preventDefault(); bicimle('italik'); return; }
    if (k === 'e') { e.preventDefault(); bicimle('kod'); return; }
    if (k === 'k') { e.preventDefault(); bicimle('baglanti'); return; }
    if (k === '+' || k === '=' || k === '*') { e.preventDefault(); puntoDegistir(1); return; }
    if (k === '-' || k === '_') { e.preventDefault(); puntoDegistir(-1); return; }
  }
});

/* ------------------------------- olay bağlama ---------------------------- */

anSayfaDugmeleriniBagla();
function anSayfaDugmeleriniBagla() {
  $$('#baslikCubugu button').forEach((d) => {
    d.addEventListener('click', () => {
      const seviye = Number(d.dataset.seviye);
      blokTipiAyarla(seviye === 0 ? 'p' : seviye);
    });
  });
  $('#puntoAz').addEventListener('click', () => puntoDegistir(-1));
  $('#puntoArt').addEventListener('click', () => puntoDegistir(1));
  $('#secenekDugme').addEventListener('click', (e) => {
    const k = e.currentTarget.getBoundingClientRect();
    sayfaSecenekMenusu(k.left, k.bottom + 4);
  });
  $('#copDugme').addEventListener('click', () => copPaneliAc().catch(hataGoster));
  $('#notAdi').addEventListener('click', () => {
    if (durum.mod === 'ana') anaSayfayaDon().catch(hataGoster);
  });
}

document.addEventListener('pointerdown', (e) => {
  if (!copPaneli) return;
  if (copPaneli.contains(e.target) || e.target.closest('#copDugme')) return;
  copKapat();
});

const agacSar = $('#agacSar');
agacSar.addEventListener('dragover', (e) => {
  if (!durum.suruklenen) return;
  if (e.target.closest('.agacSatir')) return;
  e.preventDefault();
  e.dataTransfer.dropEffect = 'move';
});
agacSar.addEventListener('drop', (e) => {
  if (e.target.closest('.agacSatir')) return;
  if (!durum.suruklenen) return;
  e.preventDefault();
  const id = durum.suruklenen;
  durum.suruklenen = null;
  tasiVeAc(id, '', null);
});

window.addEventListener('blur', () => {
  if (durum.kirli) kaydet().catch(() => {});
});
document.addEventListener('visibilitychange', () => {
  if (document.hidden) {
    if (durum.kirli) kaydet().catch(() => {});
    return;
  }
  // Pencere geri geldiğinde dış değişiklikleri yakala (#71/#72).
  agaciYenile(true).catch(() => {});
  if (durum.mod === 'not' && durum.aktifId && !durum.kirli) {
    sayfaDisaridanYenile(durum.aktifId).catch(() => {});
  }
});
window.addEventListener('focus', () => {
  agaciYenile(true).catch(() => {});
  if (durum.mod === 'not' && durum.aktifId && !durum.kirli) {
    sayfaDisaridanYenile(durum.aktifId).catch(() => {});
  }
});
window.addEventListener('beforeunload', () => {
  if (durum.kirli) kaydet().catch(() => {});
});

// Rust pencere kapanma isteğini alınca bekleyen kaydı bitirip kapanır.
window.ndKapat = async () => {
  try {
    clearTimeout(durum.kaydetZamanlayici);
    if (durum.aktifId) await kaydet(true);
  } catch (hata) {
    hataGoster(hata);
  }
  try { await cagir('pencere', { eylem: 'kapat' }); } catch (_) { window.close(); }
};

document.addEventListener('click', (e) => {
  if (e.target.closest('a[href^="http"]')) {
    e.preventDefault();
    cagir('baglantiAc', { url: e.target.closest('a').getAttribute('href') }).catch(() => {});
  }
});

/* -------------------------------- başlangıç ------------------------------ */

async function baslat() {
  try {
    const veri = await cagir('durum', {});
    durum.ayarlar = veri.ayarlar || {};
    durum.agac = veri.agac || [];
    durum.sonAcilanlar = veri.sonAcilanlar || [];
    durum.favoriler = veri.favoriler || [];
    durum.cop = veri.cop || [];
    (durum.ayarlar.acikKlasorler || []).forEach((k) => durum.acikKlasorler.add(k));

    temayiUygula();
    paneliUygula();
    veri.ayarlar && (durum.ayarlar = veri.ayarlar);

    try {
      durum.sayfaListesi = await cagir('sayfaListesi', {});
    } catch (_) {
      durum.sayfaListesi = [];
    }

    agacCiz();
    ikonalariYerle();

    const acilistaAna = durum.ayarlar.acilistaAnaSayfa !== false;
    const sonYol = durum.ayarlar.sonNotYolu;

    if (!acilistaAna && sonYol) {
      const varMi = durum.sayfaListesi.some((s) => s.id === sonYol);
      if (varMi) {
        await sayfaAc(sonYol, { kaydetOnce: false });
        return;
      }
    }
    await anaSayfayaDon();
  } catch (hata) {
    hataGoster(hata);
    try {
      modAyarla('ana');
      anaSayfaCiz();
    } catch (_) { /* yok say */ }
  }
}

baslat();

/* Geliştirme sırasında NOTDEFTERI_TEST=1 ile ana akışları dener. */
/* Görsel test sürücüsü ayrı modülde (05-test.js); üretimde yüklenmez. */

async function ozTest() {
  const not = (mesaj) => hataBildir('ozTest', mesaj);
  try {
    not('başladı');
    const markdown = '# Başlık\n\nBirinci satır\nİkinci satır\n\n- [x] Görev\n\n> Alıntı\n\n```rust\nfn main() {}\n```\n';
    const bloklar = markdownBloklara(markdown);
    const geri = bloklariMarkdown(bloklar);
    if (!geri.includes('# Başlık') || !geri.includes('- [x] Görev')) {
      throw new Error('Markdown gidiş-dönüşü bozuk');
    }
    const html = await bloklariHtml(bloklar);
    if (!html.includes('<h1>')) throw new Error('HTML çıktısı bozuk');
    not('markdown ve html tamam');

    await cagir('yeni', { ustKlasor: null, ad: 'TEST Sayfa', markdown });
    await agaciYenile(true);
    const liste = await cagir('sayfaListesi', {});
    const hedef = liste.find((s) => s.ad === 'TEST Sayfa');
    if (!hedef) throw new Error('Yeni sayfa listede yok');
    await sayfaAc(hedef.id, { kaydetOnce: false });
    if (editor.children.length < 5) throw new Error('Bloklar çizilmedi');
    if (durum.bloklar[0].t !== 'h') throw new Error('Başlık ayrıştırılmadı');
    not('sayfa açıldı');

    degisiklik();
    await kaydet(true);
    not('kayıt tamam');

    const sonuclar = await cagir('ara', { sorgu: 'Görev', icerikDahil: true, sinir: 10 });
    if (!Array.isArray(sonuclar) || !sonuclar.length) throw new Error('İçerik araması sonuç vermedi');
    not('arama tamam');

    await cagir('copListesi', {});
    await cagir('gecmis', { id: durum.aktifId });
    not('çöp ve geçiş tamam');

    temaDegistir(1);
    not('tema tamam');

    hizliBulucu();
    if (durum.aktifModal) durum.aktifModal.kapat();
    kisayollarPenceresi();
    if (durum.aktifModal) durum.aktifModal.kapat();
    not('modallar tamam');

    bulCubuguAc();
    bulAra('Görev');
    bulKapat();
    not('bul tamam');

    await anaSayfayaDon();
    not('TÜM TESTLER TAMAM');
  } catch (hata) {
    not(`HATA: ${hata && hata.message ? hata.message : hata}`);
  }
}
