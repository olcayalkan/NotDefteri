'use strict';

/* Yalnızca NOTDEFTERI_TEST=1 ile enjekte edilir: tüm özellikler tek tek gezilir. */
window.addEventListener('nd-test', () => {
  setTimeout(ozTestGorsel, 500);
});

async function adim(ad, not = '') {
  await cagir('testAdim', { ad, not });
}

/* Ekran görüntüsü alınan her adımda DOM ölçümleriyle görsel kusurları bulur. */
function gorselDenetim(ad) {
  const sorunlar = [];
  const ekle = (mesaj) => sorunlar.push(mesaj);
  const vw = window.innerWidth;
  const vh = window.innerHeight;
  if (document.documentElement.scrollWidth > vw + 1) {
    ekle(`yatay taşma: ${document.documentElement.scrollWidth} > ${vw}`);
  }
  if (document.documentElement.scrollHeight > vh + 1) {
    ekle(`dikey taşma: ${document.documentElement.scrollHeight} > ${vh}`);
  }

  const gorunur = (el) => {
    let n = el;
    while (n && n !== document.documentElement && n !== document.body) {
      const s = getComputedStyle(n);
      if (s.display === 'none' || s.visibility === 'hidden' || Number(s.opacity) < 0.05) return false;
      n = n.parentElement;
    }
    const r = el.getBoundingClientRect();
    if (r.width <= 0 || r.height <= 0) return false;
    if (r.right <= 0 || r.left >= window.innerWidth || r.bottom <= 0 || r.top >= window.innerHeight) {
      return false;
    }
    let ust = el.parentElement;
    while (ust && ust !== document.body) {
      const us = getComputedStyle(ust);
      if (us.overflow === 'hidden' || us.overflowX === 'hidden' || us.overflow === 'clip') {
        const ur = ust.getBoundingClientRect();
        const gorunenGenislik = Math.min(r.right, ur.right) - Math.max(r.left, ur.left);
        const gorunenYukseklik = Math.min(r.bottom, ur.bottom) - Math.max(r.top, ur.top);
        if (gorunenGenislik < 1 || gorunenYukseklik < 1) return false;
      }
      ust = ust.parentElement;
    }
    return true;
  };
  const kutu = (secici) => {
    const el = $(secici);
    return el && gorunur(el) ? el.getBoundingClientRect() : null;
  };
  const baslik = kutu('#baslik');
  const panel = kutu('#panel');
  const icerik = kutu('#icerik');
  if (!baslik) ekle('#baslik görünmüyor');
  if (baslik && (baslik.left < -1 || baslik.top < -1 || baslik.right > vw + 1 || baslik.bottom > vh + 1)) {
    ekle(`başlık çubuğu ekran dışında: ${JSON.stringify({ l: baslik.left, t: baslik.top, r: baslik.right, b: baslik.bottom })}`);
  }
  if (panel && icerik && icerik.left < panel.right - 2) {
    ekle(`panel/içerik çakışması: panel.right=${Math.round(panel.right)}, içerik.left=${Math.round(icerik.left)}`);
  }
  if (panel && (panel.right > vw + 1 || panel.bottom > vh + 1)) ekle('kenar paneli ekran dışında');

  for (const el of $$('[data-ikon]')) {
    if (gorunur(el) && !el.innerHTML.trim()) ekle(`ikon boş: ${el.tagName}#${el.id || '-'}.${el.className || '-'}`);
  }
  for (const img of $$('#editor img')) {
    if (gorunur(img) && (!img.complete || !img.naturalWidth)) ekle(`görsel yüklenemedi: ${img.getAttribute('src')}`);
  }
  for (const blok of $$('#editor > .blok')) {
    if (!gorunur(blok)) continue;
    const r = blok.getBoundingClientRect();
    if (r.width < 4) ekle(`blok sıfır genişlikte: ${blok.className}`);
    if (icerik && r.right > icerik.right + 2) ekle(`blok taşıyor: right=${Math.round(r.right)} > ${Math.round(icerik.right)}`);
  }
  for (const el of $$('#baslik button, #panel button, .blok button, .modal button')) {
    if (!gorunur(el)) continue;
    const r = el.getBoundingClientRect();
    if (r.width < 9 || r.height < 9) {
      ekle(`küçük buton: ${el.id || el.textContent.trim() || el.className} ${Math.round(r.width)}x${Math.round(r.height)}`);
    }
  }
  for (const el of $$('#editor *, #panel *, #anaSayfa *, .modal *')) {
    if (!gorunur(el) || !el.childElementCount) continue;
    const s = getComputedStyle(el);
    if ((s.overflowX === 'hidden' || s.overflow === 'hidden') && el.scrollWidth > el.clientWidth + 3 && s.textOverflow !== 'ellipsis') {
      ekle(`metin kırpılıyor: ${el.className || el.tagName} ${el.scrollWidth}>${el.clientWidth}`);
    }
  }

  const arkaplani = (el) => {
    let n = el;
    while (n && n !== document.documentElement) {
      const c = getComputedStyle(n).backgroundColor;
      const m = c.match(/rgba?\((\d+),\s*(\d+),\s*(\d+)(?:,\s*([\d.]+))?\)/);
      if (m && Number(m[4] === undefined ? 1 : m[4]) > 0.7) {
        return [Number(m[1]), Number(m[2]), Number(m[3])];
      }
      n = n.parentElement;
    }
    return [255, 255, 255];
  };
  const parlaklik = (rgb) => {
    const c = rgb.map((v) => {
      const x = v / 255;
      return x <= 0.03928 ? x / 12.92 : Math.pow((x + 0.055) / 1.055, 2.4);
    });
    return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2];
  };
  for (const secici of ['#notAdi', '#yol button', '#panel button', '#anaSayfa .kartAd', '#editor .blokIcerik', '.modal .alan']) {
    for (const el of $$(secici)) {
      if (!gorunur(el) || !el.textContent.trim()) continue;
      const r = el.getBoundingClientRect();
      if (r.width < 2 || r.height < 2) continue;
      const s = getComputedStyle(el);
      const c = s.color.match(/rgba?\((\d+),\s*(\d+),\s*(\d+)/);
      const z = arkaplani(el);
      if (!c) continue;
      const l1 = parlaklik([Number(c[1]), Number(c[2]), Number(c[3])]);
      const l2 = parlaklik(z);
      const oran = (Math.max(l1, l2) + 0.05) / (Math.min(l1, l2) + 0.05);
      if (oran < 2.2) {
        ekle(`düşük kontrast (${oran.toFixed(2)}): ${secici} "${el.textContent.trim().slice(0, 28)}"`);
      }
      if (parseFloat(s.fontSize) < 9) {
        ekle(`çok küçük yazı: ${secici} ${s.fontSize}`);
      }
    }
  }

  const ozet = [...new Set(sorunlar)];
  if (ozet.length) {
    hataBildir('gorselDenetim', `GORSEL-HATA [${ad}]: ${ozet.join(' | ')}`);
  } else {
    hataBildir('gorselDenetim', `GORSEL-TEMIZ [${ad}]`);
  }
}

async function ozTestGorsel() {
  const not = (mesaj) => hataBildir('gorselTest', mesaj);
  const temizle = () => {
    try { if (durum.aktifModal) durum.aktifModal.kapat(); } catch (_) {}
    try { copKapat(); } catch (_) {}
    try { menuKapatEt(); } catch (_) {}
    try { bulKapat(); } catch (_) {}
    try { onerileriKapat(); } catch (_) {}
  };
  const guvenli = async (ad, aciklama, fn) => {
    temizle();
    try {
      await fn();
      not(`${ad} — tamam`);
    } catch (hata) {
      const mesaj = hata && hata.message ? hata.message : String(hata);
      not(`${ad} — HATA: ${mesaj}`);
    }
    try { gorselDenetim(ad); } catch (hata) { not(`DENETIM-HATA [${ad}]: ${hata && hata.message ? hata.message : hata}`); }
    await adim(ad, aciklama);
  };

  not('görsel test başladı');

  const zengin = [
    '# Görsel Test Sayfası',
    '',
    'Bu paragraf **kalın**, *italik*, ~~üstü çizili~~, `satır içi kod` ve ==vurgulu== metin içerir. [Dış bağlantı](https://example.com) ve [[KULLANIM KILAVUZU]] bağlantısı da var.',
    'Aynı paragrafın ikinci satırı — yumuşak satır sonu.',
    '',
    '## Alt başlık',
    '',
    '- Birinci madde',
    '- [ ] Yapılacak iş',
    '- [x] Tamamlanan iş',
    '',
    '1. Sıralı bir',
    '2. Sıralı iki',
    '',
    '> Bu bir alıntıdır.',
    '> Alıntının ikinci satırı.',
    '',
    '> [!⚠ sarı] Dikkat',
    '> Sarı uyarı kutusunun içeriği.',
    '',
    '> [!mavi] Bilgi',
    '> Mavi uyarı kutusunun içeriği.',
    '',
    '---',
    '',
    '```rust',
    'fn main() {',
    '    println!("merhaba");',
    '}',
    '```',
    '',
    '| Sütun 1 | Sütun 2 |',
    '| --- | --- |',
    '| A | B |',
    '',
    '<punto=20>Büyük punto ile yazılmış metin.</punto>',
    '',
    '<center>Ortalanmış metin</center>',
    ''
  ].join('\n');

  let testId = null;

  await guvenli('01-ana-sayfa', 'İlk açılış, ana sayfa ve hızlı eylemler', async () => {
    await anaSayfayaDon();
    await agaciYenile(true);
  });

  await guvenli('02-kilavuz', 'İlk kurulumda oluşturulan kullanım kılavuzu', async () => {
    const liste = await cagir('sayfaListesi', {});
    const kilavuz = liste.find((s) => (s.ad || '').toUpperCase().includes('KILAVUZ'));
    if (!kilavuz) throw new Error('Kılavuz sayfası bulunamadı');
    await sayfaAc(kilavuz.id, { kaydetOnce: false });
    if (durum.mod !== 'not') throw new Error('Kılavuz açılmadı');
  });

  await guvenli('03-yeni-sayfa', 'Yeni sayfa oluşturma ve otomatik kayıt', async () => {
    await anaSayfayaDon();
    const r = await cagir('yeni', { ustKlasor: null, ad: 'GÖRSEL TEST SAYFASI', markdown: zengin });
    testId = r.id;
    await agaciYenile(true);
    await sayfaAc(testId, { kaydetOnce: false });
    if (durum.bloklar.length < 10) throw new Error('Bloklar ayrıştırılmadı');
    if (durum.bloklar[0].t !== 'h') throw new Error('Başlık ayrıştırılmadı');
    await kaydet(true);
  });

  await guvenli('04-blok-turleri', 'Başlıklar, paragraf, liste, görev, alıntı, uyarı, kod, tablo', async () => {
    await anaSayfayaDon();
    await sayfaAc(testId, { kaydetOnce: false });
  });

  await guvenli('05-gorsel', 'Görsel ekleme ve yeniden boyutlandırma', async () => {
    const cv = document.createElement('canvas');
    cv.width = 200; cv.height = 110;
    const cx = cv.getContext('2d');
    const gr = cx.createLinearGradient(0, 0, 200, 110);
    gr.addColorStop(0, '#e1547a'); gr.addColorStop(1, '#2b8cd0');
    cx.fillStyle = gr; cx.fillRect(0, 0, 200, 110);
    cx.fillStyle = '#ffffff'; cx.font = 'bold 26px sans-serif';
    cx.fillText('TEST GÖRSEL', 30, 64);
    const g = await cagir('gorselKaydet', {
      id: testId, veriUrl: cv.toDataURL('image/png'), ad: 'ornek.png', bolumBasligi: ''
    });
    const govde = zengin + `\n![](${g.yol}){160x88}\n`;
    await cagir('kaydet', { id: testId, govde, ustbilgi: {}, otomatikAd: false });
    await anaSayfayaDon();
    await sayfaAc(testId, { kaydetOnce: false });
    const img = $('#editor img');
    if (!img) throw new Error('Görsel çizilmedi');
    const sonuc = await new Promise((coz) => {
      if (img.complete) return coz(`complete=${img.naturalWidth}`);
      img.addEventListener('load', () => coz(`load=${img.naturalWidth}`), { once: true });
      img.addEventListener('error', () => coz('error'), { once: true });
      setTimeout(() => coz('zaman-aşımı'), 1500);
    });
    if (!/^(?:complete|load)=[1-9]\d*$/.test(sonuc)) {
      throw new Error(`Görsel yüklenemedi: ${sonuc}`);
    }
    if (!img.getAttribute('src').startsWith('http://nd.dosya/')) {
      throw new Error(`Beklenmeyen görsel adresi: ${img.getAttribute('src')}`);
    }
    not(`görsel yükleme: ${sonuc}`);
  });

  await guvenli('06-bicim-cubugu', 'Seçim biçim çubuğu', async () => {
    const guclu = [...$$('#editor *')].find((el) =>
      !el.childElementCount && el.textContent.includes('kalın') &&
      Number(getComputedStyle(el).fontWeight) >= 600);
    if (!guclu) throw new Error('Biçimlendirilmiş metin bulunamadı');
    const aralik = document.createRange();
    aralik.selectNodeContents(guclu);
    const sec = window.getSelection();
    sec.removeAllRanges(); sec.addRange(aralik);
    secimCubuguOlustur(); secimCubuguGuncelle();
    if ($('#bicimCubugu').classList.contains('gizli')) throw new Error('Biçim çubuğu görünmedi');
  });

  await guvenli('07-bul', 'Not içinde bul ve vurgulama', async () => {
    bulCubuguAc();
    bulAra('paragraf');
  });

  await guvenli('08-icindekiler', 'İçindekiler paneli ve başlık bağlantıları', async () => {
    bulKapat();
    geriBaglantilariYukle();
    icindekilerCiz();
    if (icindekiler.classList.contains('gizli')) throw new Error('İçindekiler görünmedi');
  });

  await guvenli('09-slash-menu', 'Blok ekleme (/) menüsü', async () => {
    const alan = $$('#editor [contenteditable="true"]').find((el) => el.classList.contains('blokIcerik'));
    if (!alan) throw new Error('Düzenlenebilir blok yok');
    const idx = Number(alan.closest('.blok').dataset.idx);
    alan.textContent = '/';
    const aralik = document.createRange();
    aralik.selectNodeContents(alan); aralik.collapse(false);
    const sec = window.getSelection(); sec.removeAllRanges(); sec.addRange(aralik);
    alan.focus();
    onerileriGuncelle(alan, idx);
    if (!durum.slash) throw new Error('Slash menüsü açılmadı');
  });

  await guvenli('10-wikilink', '[[ sayfa bağlantısı önerileri', async () => {
    const alan = $$('#editor [contenteditable="true"]').find((el) => el.classList.contains('blokIcerik'));
    if (!alan) throw new Error('Düzenlenebilir blok yok');
    const idx = Number(alan.closest('.blok').dataset.idx);
    alan.textContent = '[[';
    const aralik = document.createRange();
    aralik.selectNodeContents(alan); aralik.collapse(false);
    const sec = window.getSelection(); sec.removeAllRanges(); sec.addRange(aralik);
    alan.focus();
    onerileriGuncelle(alan, idx);
    if (!durum.baglanti) throw new Error('Bağlantı menüsü açılmadı');
  });

  await guvenli('11-sayfa-secenekleri', 'Sayfa seçenekleri menüsü', async () => {
    onerileriKapat();
    sayfaSecenekMenusu(window.innerWidth - 260, 120);
    if (!$('#menuKatman').classList.contains('acik')) throw new Error('Menü açılmadı');
  });

  await guvenli('12-agac', 'Kenar paneli ağaç, sabitlenen sayfalar ve favoriler', async () => {
    menuKapatEt();
    durum.acikKlasorler.add('GÖRSEL TEST');
    await cagir('sabitle', { id: testId });
    await cagir('mentese', { id: testId, ekle: true });
    await agaciYenile(true);
    agacCiz();
  });

  await guvenli('13-arama', 'Kenar paneli araması ve sonuçlar', async () => {
    aramaAlani.value = 'Görsel';
    aramaAlani.dispatchEvent(new Event('input', { bubbles: true }));
    await new Promise((r) => setTimeout(r, 350));
  });

  await guvenli('14-hizli-bulucu', 'Hızlı sayfa bulucu', async () => {
    aramaAlani.value = '';
    aramaAlani.dispatchEvent(new Event('input', { bubbles: true }));
    hizliBulucu();
    const girdi = $('#modalKatman input');
    if (girdi) { girdi.value = 'TEST'; girdi.dispatchEvent(new Event('input', { bubbles: true })); }
    await new Promise((r) => setTimeout(r, 300));
  });

  await guvenli('15-gecmis', 'Sayfa geçmişi ve sürüm listesi', async () => {
    if (durum.aktifModal) durum.aktifModal.kapat();
    await sayfaGecmisi();
  });

  await guvenli('16-cop', 'Çöp kutusu paneli', async () => {
    if (durum.aktifModal) durum.aktifModal.kapat();
    await copPaneliAc();
  });

  await guvenli('17-tema-sepya', 'Sepya teması', async () => {
    copKapat();
    if (durum.mod !== 'not') await sayfaAc(testId, { kaydetOnce: false });
    temaDegistir(0);
    await new Promise((r) => setTimeout(r, 150));
  });

  await guvenli('18-tema-terminal', 'Terminal (koyu) teması', async () => {
    temaDegistir(1);
    await new Promise((r) => setTimeout(r, 150));
  });

  await guvenli('19-tema-yesil', 'Yeşilimsi kağıt teması', async () => {
    temaDegistir(2);
    await new Promise((r) => setTimeout(r, 150));
  });

  await guvenli('20-tema-gri', 'Gri kağıt teması', async () => {
    temaDegistir(3);
    await new Promise((r) => setTimeout(r, 150));
  });

  await guvenli('21-tam-genislik', 'Tam genişlik ve küçük yazı seçenekleri', async () => {
    durum.ustbilgi.genislik = 'tam';
    durum.ustbilgi.yazi = 'kucuk';
    sayfaGorunumuUygula();
    degisiklik();
    await kaydet(true);
  });

  await guvenli('22-menu', 'Uygulama menüsü', async () => {
    menuAc(220, 90, [
      { baslik: 'Dosya' },
      { ad: 'Yeni not', kisa: 'Ctrl+N', eylem: () => yeniSayfa() },
      { ad: 'Kaydet', kisa: 'Ctrl+S', eylem: () => kaydet(true) },
      { ayrac: true },
      { ad: 'PDF olarak dışa aktar', kisa: 'Ctrl+Shift+E', eylem: () => disaAktar('pdf') },
      { ad: 'Markdown olarak dışa aktar', eylem: () => disaAktar('md') },
      { ayrac: true },
      { ad: 'Tema değiştir', kisa: 'Ctrl+Shift+T', eylem: () => temaDegistir(durum.tema + 1) }
    ]);
  });

  await guvenli('23-sablon', 'Şablondan yeni sayfa', async () => {
    menuKapatEt();
    sablonSec();
  });

  await guvenli('24-yeniden-adlandir', 'Sayfayı yeniden adlandırma diyaloğu', async () => {
    if (durum.aktifModal) durum.aktifModal.kapat();
    await anaSayfayaDon();
    await sayfaAc(testId, { kaydetOnce: false });
    sayfaYenidenAdlandir().catch(() => {});
    await new Promise((r) => setTimeout(r, 150));
  });

  await guvenli('25-kisayollar', 'Kısayollar penceresi', async () => {
    if (durum.aktifModal) durum.aktifModal.kapat();
    kisayollarPenceresi();
  });

  await guvenli('26-panel-genis', 'Kenar panelini genişletme', async () => {
    if (durum.aktifModal) durum.aktifModal.kapat();
    durum.ayarlar.kenarPanelGenislik = 320;
    durum.ayarlar.kenarPanelGizli = false;
    paneliUygula();
    await cagir('ayarYaz', { anahtar: 'kenarPanelGenislik', deger: 320 }).catch(() => {});
  });

  await guvenli('27-panel-gizli', 'Kenar paneli gizli', async () => {
    durum.ayarlar.kenarPanelGizli = true;
    paneliUygula();
    await cagir('ayarYaz', { anahtar: 'kenarPanelGizli', deger: true }).catch(() => {});
  });

  await guvenli('28-ana-sayfa-dolu', 'Ana sayfa, son açılanlar ve saat', async () => {
    durum.ayarlar.kenarPanelGizli = false;
    durum.ayarlar.kenarPanelGenislik = 190;
    paneliUygula();
    await cagir('ayarYaz', { anahtar: 'kenarPanelGizli', deger: false }).catch(() => {});
    temaDegistir(0);
    await anaSayfayaDon();
    await agaciYenile(true);
    if (!$('#anasayfaSaat')) throw new Error('Ana sayfa saati yok');
  });

  await guvenli('29-disa-aktar', 'Markdown dışa aktarma', async () => {
    const s = await cagir('sayfa', { id: testId });
    const r = await cagir('disaAktar', {
      icerik: s.govde || '', onAd: 'gorsel-test', uzanti: 'md'
    });
    if (!r.yol) throw new Error('Dışa aktarma yolu yok');
    not(`dışa aktarılan dosya: ${r.yol}`);
  });

  // Derin doğrulama: ekrana ek olarak işlevlerin sonuçlarını denetler.
  await guvenli('30-md-donusum', 'Markdown gidiş-dönüşü, tüm biçimler', async () => {
    const md = [
      '# Derin Başlık',
      '',
      '**kalın** *italik* ~~üstü~~ `kod` ==vurgu== [[Bağlantı]]',
      '',
      '- [x] Görev',
      '',
      '> [!⚠ sarı] Bilgi',
      '> İkinci satır',
      '',
      '| A | B |',
      '| --- | --- |',
      '| 1 | 2 |',
      '',
      '```js',
      'const x = 1;',
      '```',
      ''
    ].join('\n');
    const bloklar = markdownBloklara(md);
    const geri = bloklariMarkdown(bloklar);
    const beklenen = ['# Derin Başlık', '**kalın**', '*italik*', '~~üstü~~', '`kod`', '==vurgu==', '[[Bağlantı]]', '- [x] Görev', '[!⚠ sarı]', 'İkinci satır', '| A | B |', '```js'];
    const eksik = beklenen.filter((p) => !geri.includes(p));
    if (eksik.length) throw new Error(`Markdown kaybı: ${eksik.join(', ')}`);
    not(`md-donusum: ${bloklar.length} blok, ${geri.length} karakter`);
  });

  await guvenli('31-icerik-arama', 'İçerik araması ve silme', async () => {
    const r = await cagir('yeni', { ustKlasor: null, ad: 'DERIN ARA SAYFASI', markdown: 'DERIN-ARA-4931 benzersiz gövde' });
    const sonuclar = await cagir('ara', { sorgu: 'DERIN-ARA-4931', icerikDahil: true, sinir: 10 });
    if (!Array.isArray(sonuclar) || !sonuclar.some((s) => s.id === r.id)) {
      throw new Error('İçerikte arama sonucu bulunamadı');
    }
    await cagir('sil', { id: r.id });
    const liste = await cagir('sayfaListesi', {});
    if (liste.some((s) => s.id === r.id)) throw new Error('Silinen sayfa listede kaldı');
  });

  let copZarf = null;
  await guvenli('32-cop-geri-yukle', 'Çöp kutusuna silme ve geri yükleme', async () => {
    const r = await cagir('yeni', { ustKlasor: null, ad: 'DERIN COP SAYFASI', markdown: 'Geri yüklenecek içerik' });
    await cagir('sil', { id: r.id });
    const cop = await cagir('copListesi', {});
    const oge = cop.find((c) => c.ad === 'DERIN COP SAYFASI');
    if (!oge) throw new Error('Silinen sayfa çöp kutusunda yok');
    copZarf = oge.zarf;
    const geri = await cagir('copGeri', { zarf: copZarf });
    if (!geri.id) throw new Error('Geri yükleme kimlik döndürmedi');
    const sayfa = await cagir('sayfa', { id: geri.id });
    if (!sayfa || sayfa.hata) throw new Error('Geri yüklenen sayfa okunamadı');
    not(`çöp geri yükleme: ${geri.id}`);
  });

  await guvenli('33-gecmis-oku', 'Geçmiş sürüm listesi ve okuma', async () => {
    const surumler = await cagir('gecmis', { id: testId });
    if (!Array.isArray(surumler)) throw new Error('Geçmiş liste değil');
    if (surumler.length) {
      const okunan = await cagir('gecmisOku', { id: testId, surum: surumler[0].id });
      if (typeof okunan.govde !== 'string') throw new Error('Geçmiş sürüm okunamadı');
      not(`geçmiş sürüm: ${surumler[0].id}`);
    } else {
      not('geçmiş sürüm yok (10 dakikalık aralık bekleniyor)');
    }
  });

  await guvenli('34-yeniden-adlandir-komut', 'Sayfa yeniden adlandırma sonucu', async () => {
    const r = await cagir('yeni', { ustKlasor: null, ad: 'ESKI AD', markdown: 'Yeniden adlandırılacak' });
    const degisen = await cagir('yenidenAdlandir', { id: r.id, ad: 'YENI AD' });
    if (!degisen.id) throw new Error('Yeniden adlandırma kimlik döndürmedi');
    const liste = await cagir('sayfaListesi', {});
    if (!liste.some((s) => s.ad === 'YENI AD')) throw new Error('Yeni ad listede yok');
    await cagir('sil', { id: degisen.id });
  });

  let oncekiTema = 0;
  await guvenli('35-ayar-kalici', 'Ayarların diske yazılıp okunması', async () => {
    const durumYukle = await cagir('durum', {});
    oncekiTema = durumYukle.ayarlar.temaIndex || 0;
    await cagir('ayarYaz', { anahtar: 'temaIndex', deger: 2 });
    const durumYeni = await cagir('durum', {});
    if (durumYeni.ayarlar.temaIndex !== 2) throw new Error('temaIndex kalıcı olmadı');
    await cagir('ayarYaz', { anahtar: 'temaIndex', deger: oncekiTema });
    durum.ayarlar.temaIndex = oncekiTema;
    temayiUygula();
  });

  await guvenli('36-geri-yinele', 'Geri al ve yinele yığını', async () => {
    if (durum.aktifId !== testId) await sayfaAc(testId, { kaydetOnce: false });
    if (!durum.bloklar.length) throw new Error('Blok yok');
    const oncekiler = JSON.parse(JSON.stringify(durum.bloklar));
    anlikAl();
    durum.bloklar[0].html = (durum.bloklar[0].html || '') + ' EK-TEST';
    geriAl();
    if (JSON.stringify(durum.bloklar) !== JSON.stringify(oncekiler)) throw new Error('Geri alma eski durumu döndürmedi');
    ileriAl();
    if (!JSON.stringify(durum.bloklar).includes('EK-TEST')) throw new Error('Yineleme değişikliği geri getirmedi');
    durum.bloklar = oncekiler;
    durum.geri = [];
    durum.ileri = [];
    editorCiz();
  });

  await guvenli('37-kisayol-olaylari', 'Klavye kısayolları ve pencere durumu', async () => {
    const temaOnce = durum.ayarlar.temaIndex || 0;
    document.dispatchEvent(new KeyboardEvent('keydown', { key: 'T', ctrlKey: true, shiftKey: true, bubbles: true }));
    if (durum.ayarlar.temaIndex === temaOnce) throw new Error('Ctrl+Shift+T temayı değiştirmedi');
    durum.ayarlar.temaIndex = temaOnce;
    temayiUygula();
    await cagir('ayarYaz', { anahtar: 'temaIndex', deger: temaOnce });

    const panelOnce = !!durum.ayarlar.kenarPanelGizli;
    document.dispatchEvent(new KeyboardEvent('keydown', { key: 'S', ctrlKey: true, altKey: true, bubbles: true }));
    if (!!durum.ayarlar.kenarPanelGizli === panelOnce) throw new Error('Ctrl+Alt+S paneli değiştirmedi');
    durum.ayarlar.kenarPanelGizli = panelOnce;
    paneliUygula();
    await cagir('ayarYaz', { anahtar: 'kenarPanelGizli', deger: panelOnce });

    const pencere = await cagir('pencere', { eylem: 'durum' });
    if (!pencere || typeof pencere.buyuk !== 'boolean') throw new Error('Pencere durumu okunamadı');
  });

  await guvenli('38-duz-metin-markdown', 'Düz metnin Markdown gibi yeniden yorumlanmaması', async () => {
    const kaynak = [
      { t: 'p', html: '# Başlık' },
      { t: 'p', html: '- madde' },
      { t: 'p', html: '> alıntı' },
      { t: 'p', html: '1. numaralı' },
      { t: 'p', html: '---' },
      { t: 'p', html: '| tablo |' }
    ];
    const geri = markdownBloklara(bloklariMarkdown(kaynak));
    if (!geri.length || geri.some((b) => b.t !== 'p')) {
      throw new Error(`Düz metin blok değiştirdi: ${geri.map((b) => b.t).join(',')}`);
    }
    not('düz metin kaçışı korundu');
  });

  await guvenli('39-html-gomulu-gorsel', 'HTML dışa aktarmada bağımsız görsel', async () => {
    const s = await cagir('sayfa', { id: testId });
    const yol = Object.keys(s.gorseller || {})[0];
    if (!yol) throw new Error('Test sayfasında görsel yok');
    const html = await bloklariHtml([{ t: 'gorsel', yol, alt: 'Test görseli' }]);
    if (html.includes('http://nd.dosya/')) throw new Error('Uygulamaya özel görsel adresi kaldı');
    if (!html.includes('data:image/')) throw new Error('Görsel veri adresine gömülmedi');
    not('HTML görseli gömülü');
  });

  await guvenli('40-alt-ve-vurgu-css', 'Görsel alt metni ve bul vurgusu stilleri', async () => {
    const bloklar = markdownBloklara('![Açıklama](KLASOR/ornek.png)\n');
    if (!bloklar.some((b) => b.t === 'gorsel' && b.alt === 'Açıklama')) {
      throw new Error('Alt metin ayrıştırılmadı');
    }
    if (!bloklariMarkdown(bloklar).includes('![Açıklama]')) {
      throw new Error('Alt metin Markdown çıktısında yok');
    }
    const html = await bloklariHtml(bloklar);
    if (!html.includes('alt="Açıklama"')) throw new Error('Alt metin HTML çıktısında yok');
    const vurguVar = Array.from(document.styleSheets).some((kayit) => {
      try { return Array.from(kayit.cssRules).some((kural) => kural.cssText.includes('::highlight(bul)')); }
      catch (_) { return false; }
    });
    if (!vurguVar) throw new Error('Bul vurgusu için CSS kuralı yok');
    not('alt metni ve vurgu CSS');
  });

  await guvenli('41-bicim-koruma', 'Komut izi silinirken satır içi biçim korunuyor', async () => {
    const slash = sonTextSorgusunuKaldir('<b>kalın</b> /sorgu', /\s*\/[^\s/]*$/);
    if (slash !== '<b>kalın</b>') throw new Error(`Slash izi biçimi bozdu: ${slash}`);
    const baglanti = sonTextSorgusunuKaldir('<i>metin</i>[[he', /\[\[([^\[\]]*)$/);
    if (baglanti !== '<i>metin</i>') throw new Error(`Bağlantı izi biçimi bozdu: ${baglanti}`);
  });

  await guvenli('42-bolum-katla', 'Bölüm katla/aç kısayolu', async () => {
    if (durum.aktifId !== testId) await sayfaAc(testId, { kaydetOnce: false });
    const ilk = $('#editor [contenteditable="true"]');
    if (!ilk) throw new Error('Düzenlenebilir blok yok');
    ilk.focus();
    document.dispatchEvent(new KeyboardEvent('keydown', { key: '[', ctrlKey: true, altKey: true, bubbles: true }));
    if (!editor.querySelector('.blok.katli')) throw new Error('Ctrl+Alt+[ bloğu katlamadı');
    const ac = $('#editor [contenteditable="true"]');
    if (ac) ac.focus();
    document.dispatchEvent(new KeyboardEvent('keydown', { key: ']', ctrlKey: true, altKey: true, bubbles: true }));
    if (editor.querySelector('.blok.katli')) throw new Error('Ctrl+Alt+] bloğu açmadı');
  });

  await guvenli('43-parite-menu', 'macOS ile aynı menü öğeleri', async () => {
    if (durum.aktifId !== testId) await sayfaAc(testId, { kaydetOnce: false });
    if (!$('#bTamEkran')) throw new Error('Tam Ekran düğmesi yok');
    sayfaSecenekMenusu(220, 40);
    const satirlar = [...$$('#menuKatman .oge')];
    const metinler = satirlar.map((el) => el.textContent || '');
    for (const ad of ['Markdown olarak kopyala', 'Açılışta Ana Sayfa']) {
      if (!metinler.some((m) => m.includes(ad))) throw new Error(`${ad} menüde yok`);
    }
    const onceki = durum.ayarlar.acilistaAnaSayfa !== false;
    const satir = satirlar.find((el) => (el.textContent || '').includes('Açılışta Ana Sayfa'));
    satir.click();
    if ((durum.ayarlar.acilistaAnaSayfa !== false) === onceki) {
      throw new Error('Açılışta Ana Sayfa değişmedi');
    }
    durum.ayarlar.acilistaAnaSayfa = onceki;
    await cagir('ayarYaz', { anahtar: 'acilistaAnaSayfa', deger: onceki });
  });

  await guvenli('44-uyari-renkleri', 'Uyarı kutusu ekran/HTML renk doğruluğu', async () => {
    const beklenen = {
      gri: { ekran: 'rgb(107, 107, 112)', html: '128,128,128' },
      mavi: { ekran: 'rgb(61, 102, 158)', html: '40,120,220' },
      'sarı': { ekran: 'rgb(158, 120, 26)', html: '230,180,20' },
      kırmızı: { ekran: 'rgb(163, 66, 61)', html: '220,60,60' },
      'yeşil': { ekran: 'rgb(61, 122, 79)', html: '40,160,80' }
    };
    const onceki = durum.bloklar.map((b) => ({ ...b }));
    const sade = (s) => String(s || '').replace(/\s+/g, '');
    try {
      for (const [ad, ref] of Object.entries(beklenen)) {
        durum.bloklar = [{ t: 'uyari', emoji: '⚠', renk: ad, html: 'Renk denemesi' }];
        editorCiz();
        const kutu = $('#editor .blokUyari');
        if (!kutu) throw new Error(`${ad} uyarısı çizilmedi`);
        const s = getComputedStyle(kutu);
        const ekran = sade(s.getPropertyValue('--uyariRenk'));
        const dolgu = sade(s.getPropertyValue('--uyariDolgu'));
        const cizgi = sade(s.getPropertyValue('--uyariCizgi'));
        if (ekran !== sade(ref.ekran)) throw new Error(`${ad} ekran rengi ${ekran} ≠ ${sade(ref.ekran)}`);
        if (!dolgu.startsWith('rgba(') || !dolgu.endsWith(',0.16)')) throw new Error(`${ad} dolgu ${dolgu}`);
        if (!cizgi.startsWith('rgba(') || !cizgi.endsWith(',0.75)')) throw new Error(`${ad} çizgi ${cizgi}`);
        const html = await bloklariHtml(durum.bloklar);
        if (!html.includes(`rgb(${ref.html})`)) throw new Error(`${ad} HTML rengi yok`);
        if (!html.includes(`rgba(${ref.html},0.14)`)) throw new Error(`${ad} HTML dolgusu ${ref.html} paletini kullanmıyor`);
      }
      not('5 uyarı rengi ekran ve HTML paletinde doğru');
    } finally {
      durum.bloklar = onceki;
      editorCiz();
    }
  });

  await guvenli('45-kod-token-renkleri', 'Kod bloğu sözdizimi renkleri (açık/koyu tema)', async () => {
    const oncekiBloklar = durum.bloklar.map((b) => ({ ...b }));
    const oncekiTema = durum.ayarlar.temaIndex;
    const hexRgb = (hex) => {
      const n = parseInt(hex.slice(1), 16);
      return `rgb(${(n >> 16) & 255}, ${(n >> 8) & 255}, ${n & 255})`;
    };
    const sade = (s) => String(s || '').replace(/\s+/g, '');
    const palet = [
      { yorum: '#66727F', metin: '#A52A2A', sayi: '#1769AA', anahtarKelime: '#8E2CB1', tur: '#087A8C', fonksiyon: '#1769AA', operator: '#7A3FA3' },
      { yorum: '#8B949E', metin: '#A8CC8C', sayi: '#D9C97C', anahtarKelime: '#FF7AB2', tur: '#6BDFFF', fonksiyon: '#79C0FF', operator: '#D2A8FF' }
    ];
    try {
      durum.bloklar = [{
        t: 'kod', dil: 'swift',
        metin: ['// yorum', 'let ad: String = "merhaba"', 'print(ad) == 42'].join('\n')
      }];
      editorCiz();
      const pre = $('#editor pre.kodIcerik');
      if (!pre || !pre.querySelector('.kod-token')) throw new Error('Kod tokenları renklendirilmedi');
      for (let tema = 0; tema < 2; tema++) {
        durum.ayarlar.temaIndex = tema;
        temayiUygula();
        const renk = (metin) => {
          const parca = [...pre.querySelectorAll('.kod-token')].find((el) => el.textContent === metin);
          if (!parca) throw new Error(`Token bulunamadı: ${metin}`);
          return sade(getComputedStyle(parca).color);
        };
        const beklenen = {
          '// yorum': palet[tema].yorum,
          let: palet[tema].anahtarKelime,
          String: palet[tema].tur,
          '"merhaba"': palet[tema].metin,
          print: palet[tema].fonksiyon,
          '==': palet[tema].operator,
          '42': palet[tema].sayi
        };
        for (const [metin, hex] of Object.entries(beklenen)) {
          const bulunan = renk(metin);
          const hedef = sade(hexRgb(hex));
          if (bulunan !== hedef) throw new Error(`Tema ${tema} ${metin}: ${bulunan} ≠ ${hedef}`);
        }
      }
      // Yazarken renklerin yeniden uygulandığını ve metnin korunduğunu doğrula.
      pre.textContent = `${preMetni(pre)}\n// yeni yorum`;
      pre.dispatchEvent(new Event('input', { bubbles: true }));
      if (!durum.bloklar[0].metin.endsWith('// yeni yorum')) throw new Error('Kod metni düzenlemede kayboldu');
      if (![...pre.querySelectorAll('.kod-token')].some((el) => el.textContent === '// yeni yorum')) {
        throw new Error('Yeni yazılan yorum renklendirilmedi');
      }
      not('7 token türü iki temada da doğru; düzenleme korunuyor');
    } finally {
      durum.bloklar = oncekiBloklar;
      durum.ayarlar.temaIndex = oncekiTema;
      temayiUygula();
      durum.kirli = false;
      clearTimeout(durum.kaydetZamanlayici);
      editorCiz();
    }
  });

  await guvenli('46-tablo-renk-ve-olusum', 'Tablo oluşumu ve satır renkleri', async () => {
    const oncekiBloklar = durum.bloklar.map((b) => ({ ...b }));
    const oncekiTema = durum.ayarlar.temaIndex;
    const sade = (s) => String(s || '').replace(/\s+/g, '');
    const markdown = '| A | B |\n| --- | --- |\n| 1 | 2 |\n| 3 | 4 |\n| 5 | 6 |\n| 7 | 8 |\n';
    try {
      const bloklar = markdownBloklara(markdown);
      if (bloklar.length !== 1 || bloklar[0].t !== 'tablo') throw new Error('Markdown tabloya çevrilmedi');
      const geri = markdownBloklara(bloklariMarkdown(bloklar));
      if (JSON.stringify(geri[0].satirlar) !== JSON.stringify(bloklar[0].satirlar)) {
        throw new Error('Tablo gidiş-dönüşte hücreler değişti');
      }
      durum.bloklar = bloklar;
      editorCiz();
      const satirlar = [...$$('#editor .blokTablo tr')];
      if (satirlar.length !== 5) throw new Error(`Beklenen 5 satır, bulunan ${satirlar.length}`);
      if (satirlar[0].children[0].tagName !== 'TH') throw new Error('Başlık satırı TH değil');
      const zebra = [1, 2, 3, 4].map((i) => satirlar[i].classList.contains('alternatif'));
      if (JSON.stringify(zebra) !== JSON.stringify([false, true, false, true])) {
        throw new Error(`Zebra satırları yanlış: ${zebra.join(',')}`);
      }
      const parcala = (deger) => {
        const m = String(deger || '').match(/rgba?\((\d+),\s*(\d+),\s*(\d+)(?:,\s*([\d.]+))?\)/);
        return m ? { rgb: `${m[1]},${m[2]},${m[3]}`, alfa: Number(m[4] === undefined ? 1 : m[4]) } : null;
      };
      const dogru = (deger, rgb, alfa) => {
        const c = parcala(deger);
        return !!c && c.rgb === rgb && Math.abs(c.alfa - alfa) < 0.012;
      };
      for (let tema = 0; tema < 2; tema++) {
        durum.ayarlar.temaIndex = tema;
        temayiUygula();
        const metinRengi = tema === 0 ? '0,0,0' : '242,240,247';
        const kok = getComputedStyle(document.documentElement);
        const baslik = getComputedStyle(satirlar[0].children[0]).backgroundColor;
        const zebra = getComputedStyle(satirlar[2].children[0]).backgroundColor;
        const cizgi = getComputedStyle(satirlar[1].children[0]).borderTopColor;
        // WebView2 alfa kanalını 8 bite indirir; kaynak değişken tam değeri taşır.
        if (sade(kok.getPropertyValue('--tabloBaslik')) !== `rgba(${metinRengi},0.1)`) {
          throw new Error(`Tema ${tema} başlık değişkeni yanlış`);
        }
        if (sade(kok.getPropertyValue('--tabloSatir')) !== `rgba(${metinRengi},0.045)`) {
          throw new Error(`Tema ${tema} zebra değişkeni yanlış`);
        }
        if (!dogru(baslik, metinRengi, 0.10)) throw new Error(`Tema ${tema} başlık ${baslik}`);
        if (!dogru(zebra, metinRengi, 0.045)) throw new Error(`Tema ${tema} zebra ${zebra}`);
        if (!dogru(cizgi, metinRengi, 0.35)) throw new Error(`Tema ${tema} çizgi ${cizgi}`);
      }
      not('Tablo 5 satır, başlık/zebra/çizgi renkleri macOS değerinde');
    } finally {
      durum.bloklar = oncekiBloklar;
      durum.ayarlar.temaIndex = oncekiTema;
      temayiUygula();
      editorCiz();
    }
  });

  await guvenli('47-bul-duzenleme', 'Bul vurgusunun düzenlemede korunması', async () => {
    if (durum.mod !== 'not') await sayfaAc(testId, { kaydetOnce: false });
    const oncekiBloklar = durum.bloklar.map((b) => ({ ...b }));
    try {
      durum.bloklar = markdownBloklara('paragraf bir\n\nparagraf iki\n');
      editorCiz();
      bulCubuguAc();
      bulAra('paragraf');
      if (durum.bul.araliklar.length !== 2) throw new Error(`2 eşleşme beklenirken ${durum.bul.araliklar.length}`);
      bulGit(1);
      if (durum.bul.sira !== 1) throw new Error('İkinci eşleşmeye geçilemedi');

      // Belge düzenlenince arama durumu ve CSS vurguları birlikte yenilenmeli.
      const ilk = $('#editor .blokIcerik');
      ilk.textContent += ' eklendi';
      blokSenkron(ilk);
      degisiklik();
      if (durum.bul.sorgu !== 'paragraf') throw new Error('Düzenlemede arama sorgusu kayboldu');
      if (durum.bul.araliklar.length !== 2) throw new Error('Düzenlemede eşleşmeler kayboldu');
      if (durum.bul.sira !== 1) throw new Error('Düzenlemede eşleşme sırası kayboldu');
      if (!CSS.highlights || !CSS.highlights.has('bul') || !CSS.highlights.has('bulEtkin')) {
        throw new Error('Düzenlemeden sonra vurgular yok');
      }
      bulGit(1);
      if (durum.bul.sira !== 0) throw new Error('Sonraki eşleşme komutu çalışmıyor');
      not('Arama durumu düzenlemede korunuyor, sonraki/önceki çalışıyor');
    } finally {
      bulKapat();
      durum.bloklar = oncekiBloklar;
      durum.kirli = false;
      clearTimeout(durum.kaydetZamanlayici);
      editorCiz();
    }
  });

  await guvenli('48-slash-tablo', '/ menüsünden tablo ekleme', async () => {
    if (durum.mod !== 'not') await sayfaAc(testId, { kaydetOnce: false });
    const oncekiBloklar = durum.bloklar.map((b) => ({ ...b }));
    try {
      durum.bloklar = markdownBloklara('önce\n');
      editorCiz();
      const alan = $('#editor .blokIcerik');
      if (!alan) throw new Error('Düzenlenebilir blok yok');
      alan.textContent = '/tablo';
      const aralik = document.createRange();
      aralik.selectNodeContents(alan); aralik.collapse(false);
      const sec = window.getSelection(); sec.removeAllRanges(); sec.addRange(aralik);
      alan.focus();
      onerileriGuncelle(alan, 0);
      if (!durum.slash) throw new Error('Slash menüsü açılmadı');
      const secenek = $$('.blokMenu .oge').find((el) => el.textContent.includes('Tablo'));
      if (!secenek) throw new Error('/ menüsünde Tablo seçeneği yok');
      secenek.click();
      if (!$('#modalKatman .modal')) throw new Error('Tablo boyut penceresi açılmadı');

      const girdiler = $$('#modalKatman input[type="number"]');
      if (girdiler.length !== 2) throw new Error('Satır/sütun alanları yok');
      girdiler[0].value = '1';
      $$('#modalKatman button').find((b) => b.textContent === 'Ekle').click();
      if (!$('#modalKatman .modal')) throw new Error('Geçersiz boyut kabul edildi');

      girdiler[0].value = '5';
      girdiler[1].value = '4';
      $$('#modalKatman button').find((b) => b.textContent === 'Ekle').click();
      await new Promise((r) => setTimeout(r, 50));
      if ($('#modalKatman .modal')) throw new Error('Tablo boyut penceresi kapanmadı');

      const b = durum.bloklar[0];
      if (!b || b.t !== 'tablo') throw new Error('Tablo bloğu oluşmadı');
      if (b.satirlar.length !== 5 || b.satirlar.some((s) => s.length !== 4)) {
        throw new Error('Tablo boyutu yanlış');
      }
      const duz = (html) => { const d = document.createElement('div'); d.innerHTML = html; return d.textContent; };
      if (duz(b.satirlar[0][0]) !== 'Başlık 1' || duz(b.satirlar[0][3]) !== 'Başlık 4' ||
          duz(b.satirlar[1][0]) !== 'Hücre') {
        throw new Error('Başlık/hücre metinleri yanlış');
      }
      const satirlar = $$('#editor .blokTablo tr');
      if (satirlar.length !== 5 || satirlar[0].querySelectorAll('th').length !== 4) {
        throw new Error('Tablo DOM olarak yanlış çizildi');
      }
      const geri = markdownBloklara(bloklariMarkdown(durum.bloklar));
      if (JSON.stringify(geri[0].satirlar) !== JSON.stringify(b.satirlar)) {
        throw new Error('Yeni tablo Markdown gidiş-dönüşte bozuldu');
      }
      not('Tablo 5×4 oluşturuldu, sınır denetimi ve Markdown dönüşümü doğru');
    } finally {
      if (durum.aktifModal) durum.aktifModal.kapat();
      onerileriKapat();
      durum.bloklar = oncekiBloklar;
      durum.kirli = false;
      clearTimeout(durum.kaydetZamanlayici);
      editorCiz();
    }
  });

  await guvenli('49-sag-tik-menu', 'İçerik sağ tık menüsü ve Görünüm alt menüsü', async () => {
    if (durum.mod !== 'not') await sayfaAc(testId, { kaydetOnce: false });
    const oncekiBloklar = durum.bloklar.map((b) => ({ ...b }));
    const oncekiTema = durum.tema;
    const satirBul = (kutu, ad) => [...kutu.querySelectorAll('.oge')].find((el) => el.textContent.includes(ad));
    try {
      durum.bloklar = markdownBloklara('sağ tık denemesi\n');
      editorCiz();
      const alan = $('#editor .blokIcerik');
      alan.dispatchEvent(new MouseEvent('contextmenu', {
        bubbles: true, cancelable: true, clientX: 180, clientY: 160
      }));
      const kutu = $('#menuKatman .menu:not(.altMenu)');
      if (!kutu) throw new Error('Sağ tık menüsü açılmadı');
      for (const ad of ['Ortala', 'Sola yasla', 'Kopyala', 'Geri al', 'Görünüm']) {
        if (!satirBul(kutu, ad)) throw new Error(`Menüde ${ad} yok`);
      }
      const gorunum = satirBul(kutu, 'Görünüm');
      gorunum.dispatchEvent(new MouseEvent('mouseenter'));
      const alt = $('#menuKatman .altMenu');
      if (!alt) throw new Error('Görünüm alt menüsü açılmadı');
      for (const ad of ['Sepya', 'Terminal', 'Yeşilimsi Kağıt', 'Gri Kağıt', 'Küçük yazı', 'Tam genişlik', 'Tam Ekran']) {
        if (!satirBul(alt, ad)) throw new Error(`Görünüm menüsünde ${ad} yok`);
      }
      satirBul(alt, 'Terminal').click();
      if (durum.tema !== 1) throw new Error('Menüden tema seçimi uygulanmadı');
      if ($('#menuKatman .menu')) throw new Error('Tema seçilince menü kapanmadı');
      not('Sağ tık menüsü ve Görünüm alt menüsü macOS öğeleriyle açılıyor');
    } finally {
      menuKapatEt();
      durum.bloklar = oncekiBloklar;
      durum.tema = oncekiTema;
      durum.ayarlar.temaIndex = oncekiTema;
      temayiUygula();
      durum.kirli = false;
      clearTimeout(durum.kaydetZamanlayici);
      editorCiz();
    }
  });

  await guvenli('50-sag-tik-gorunum', 'Sağ tıkla görünüm ve hizalama değiştirme', async () => {
    if (durum.mod !== 'not') await sayfaAc(testId, { kaydetOnce: false });
    const oncekiBloklar = durum.bloklar.map((b) => ({ ...b }));
    const oncekiUstbilgi = { ...durum.ustbilgi };
    const gercekKaydet = kaydet;
    window.kaydet = async () => {};
    const satirBul = (kutu, ad) => [...kutu.querySelectorAll('.oge')].find((el) => el.textContent.includes(ad));
    const sagTik = () => {
      const alan = $('#editor .blokIcerik');
      if (!alan) throw new Error('Düzenlenebilir blok yok');
      alan.dispatchEvent(new MouseEvent('contextmenu', {
        bubbles: true, cancelable: true, clientX: 180, clientY: 160
      }));
      return $('#menuKatman .menu:not(.altMenu)');
    };
    const gorunumAc = () => {
      const kutu = sagTik();
      if (!kutu) throw new Error('Sağ tık menüsü açılmadı');
      satirBul(kutu, 'Görünüm').dispatchEvent(new MouseEvent('mouseenter'));
      const alt = $('#menuKatman .altMenu');
      if (!alt) throw new Error('Görünüm alt menüsü açılmadı');
      return alt;
    };
    try {
      durum.bloklar = markdownBloklara('hizalama denemesi\n');
      durum.ustbilgi.yazi = '';
      durum.ustbilgi.genislik = '';
      sayfaGorunumuUygula();
      editorCiz();
      satirBul(gorunumAc(), 'Küçük yazı').click();
      if (!editor.classList.contains('kucukYazi')) throw new Error('Küçük yazı uygulanmadı');
      satirBul(gorunumAc(), 'Tam genişlik').click();
      if (!editor.classList.contains('tamGenislik')) throw new Error('Tam genişlik uygulanmadı');

      const kutu = sagTik();
      satirBul(kutu, 'Ortala').click();
      if (durum.bloklar[0].orta !== true) throw new Error('Ortala uygulanmadı');
      satirBul(sagTik(), 'Sola yasla').click();
      if (durum.bloklar[0].orta !== false) throw new Error('Sola yasla uygulanmadı');
      not('Sağ tıkla küçük yazı, tam genişlik ve hizalama çalışıyor');
    } finally {
      window.kaydet = gercekKaydet;
      menuKapatEt();
      durum.bloklar = oncekiBloklar;
      durum.ustbilgi = oncekiUstbilgi;
      sayfaGorunumuUygula();
      durum.kirli = false;
      clearTimeout(durum.kaydetZamanlayici);
      editorCiz();
    }
  });

  await guvenli('51-enter-bos-satir', 'Enter boş satır açıyor ve kayıtta korunuyor', async () => {
    if (durum.mod !== 'not') await sayfaAc(testId, { kaydetOnce: false });
    const oncekiBloklar = durum.bloklar.map((b) => ({ ...b }));
    const gercekKaydet = kaydet;
    window.kaydet = async () => {};
    try {
      durum.bloklar = [{ t: 'p', html: '' }];
      editorCiz();
      odakla(0, 'son');
      const alan = $('#editor .blokIcerik');
      alan.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', bubbles: true, cancelable: true }));
      if (durum.bloklar.length !== 2) throw new Error(`2 blok beklenirken ${durum.bloklar.length} bulundu`);
      const geri = markdownBloklara(bloklariMarkdown(durum.bloklar));
      if (geri.length !== 2 || geri[1].t !== 'p' || duzMetin(geri[1].html || '').trim()) {
        throw new Error('Boş satır Markdown gidiş-dönüşünde kayboldu');
      }
      not('Enter boş satır açtı ve boşluk kaydedildi');
    } finally {
      window.kaydet = gercekKaydet;
      durum.bloklar = oncekiBloklar;
      durum.kirli = false;
      clearTimeout(durum.kaydetZamanlayici);
      editorCiz();
    }
  });

  await guvenli('52-sag-tik-yapistir', 'Sağ tıkla yapıştırma seçimi koruyor', async () => {
    if (durum.mod !== 'not') await sayfaAc(testId, { kaydetOnce: false });
    const oncekiBloklar = durum.bloklar.map((b) => ({ ...b }));
    const gercekKaydet = kaydet;
    window.kaydet = async () => {};
    const gercekClipboard = navigator.clipboard;
    Object.defineProperty(navigator, 'clipboard', {
      configurable: true,
      value: { readText: async () => 'EK-' }
    });
    try {
      durum.bloklar = [{ t: 'p', html: 'birinci' }, { t: 'p', html: 'ikinci' }];
      editorCiz();
      const alan = editor.children[1].querySelector('.blokIcerik');
      const aralik = document.createRange();
      aralik.selectNodeContents(alan);
      aralik.collapse(true);
      const secim = window.getSelection();
      secim.removeAllRanges();
      secim.addRange(aralik);
      alan.dispatchEvent(new MouseEvent('contextmenu', {
        bubbles: true, cancelable: true, clientX: 180, clientY: 180
      }));
      const kutu = $('#menuKatman .menu:not(.altMenu)');
      if (!kutu) throw new Error('Sağ tık menüsü açılmadı');
      const yapistir = [...kutu.querySelectorAll('.oge')].find((el) => el.textContent.includes('Yapıştır'));
      if (!yapistir) throw new Error('Yapıştır seçeneği yok');
      yapistir.click();
      await new Promise((coz) => setTimeout(coz, 30));
      const sonuc = durum.bloklar[1] && durum.bloklar[1].html || '';
      if (!sonuc.startsWith('EK-')) throw new Error(`Yapıştırılan metin yanlış yerde: ${sonuc}`);
      not('Sağ tık yapıştırması imlecin olduğu bloğa yazdı');
    } finally {
      if (gercekClipboard) Object.defineProperty(navigator, 'clipboard', { configurable: true, value: gercekClipboard });
      else delete navigator.clipboard;
      window.kaydet = gercekKaydet;
      menuKapatEt();
      durum.bloklar = oncekiBloklar;
      durum.kirli = false;
      clearTimeout(durum.kaydetZamanlayici);
      editorCiz();
    }
  });

  await guvenli('53-ikon-ve-dugme-hizasi', 'Dosya ikonları ve düğme hizalaması', async () => {
    for (const secici of ['#anaSayfaDugme svg', '#copDugme svg', '#bTamEkran svg']) {
      if (!$(secici)) throw new Error(`${secici} ikonu yok`);
    }
    const klasorSatir = satirOlustur({
      ad: 'Alt notları olan sayfa', id: 'ikon-test', klasor: '', sayfa: true,
      cocuklar: [{ ad: 'çocuk' }], derinlik: 0
    });
    if (!klasorSatir.querySelector('.simge path[d^="M3.5 7.5"]')) {
      throw new Error('Alt sayfası olan not klasör ikonuyla gösterilmiyor');
    }
    const yaprakSatir = satirOlustur({
      ad: 'Yaprak sayfa', id: 'ikon-test-2', klasor: '', sayfa: true, cocuklar: [], derinlik: 0
    });
    if (!yaprakSatir.querySelector('.simge path[d^="M9 12.5h6"]')) {
      throw new Error('Yaprak not dosya ikonuyla gösterilmiyor');
    }
    const oncekiSon = durum.sonAcilanlar;
    durum.sonAcilanlar = [{ ad: 'İkon denemesi', id: testId, yol: 'Notlar', tarih: Date.now() }];
    anaSayfaCiz();
    if (!$('#anaSayfa .kartIkon svg path[d^="M9 12.5h6"]')) {
      throw new Error('Son açılan kartında dosya ikonu yok');
    }
    durum.sonAcilanlar = oncekiSon;
    anaSayfaCiz();
    const m = modalAc({ baslik: 'Düğme hizası', dar: true });
    m.govde.appendChild(dugmeSatiri([
      { ad: 'İptal', eylem: () => {} },
      { ad: 'Tamam', vurgu: true, eylem: () => {} }
    ]));
    const satir = m.govde.querySelector('.modalDugmeler');
    const dugmeler = satir ? [...satir.querySelectorAll('button')] : [];
    if (dugmeler.length !== 2) throw new Error('Modal düğme satırı oluşmadı');
    const satirKutu = satir.getBoundingClientRect();
    const sonKutu = dugmeler[dugmeler.length - 1].getBoundingClientRect();
    if (Math.abs(satirKutu.right - sonKutu.right) > 3) {
      throw new Error(`Modal düğmeleri sağa hizalı değil: ${Math.round(satirKutu.right)}/${Math.round(sonKutu.right)}`);
    }
    m.kapat();
    not('İkonlar ve modal düğme hizası düzeltildi');
  });

  await guvenli('54-bosluga-tik-yeni-satir', 'İpucu/çerçeve yok, boş zemin yeni satır açıyor', async () => {
    if (durum.mod !== 'not') await sayfaAc(testId, { kaydetOnce: false });
    const oncekiBloklar = durum.bloklar.map((b) => ({ ...b }));
    const gercekKaydet = kaydet;
    window.kaydet = async () => {};
    try {
      durum.bloklar = [{ t: 'p', html: 'bir' }, { t: 'p', html: 'iki' }];
      editorCiz();
      if ($('#editor [data-ipucu]')) throw new Error('Editörde hâlâ yazma ipucu var');
      const alan = $('#editor .blokIcerik');
      odakla(0, 'son');
      const stil = getComputedStyle(alan);
      // WebView2, outline-style: none iken genişliği 3px raporlayabilir; stil belirleyicidir.
      if (stil.outlineStyle !== 'none') throw new Error(`Yazı alanında odak çerçevesi var: ${stil.outlineStyle}`);
      const ipucu = getComputedStyle(alan, '::before');
      if (ipucu.content && ipucu.content !== 'none' && ipucu.content !== 'normal' && ipucu.content !== '""') {
        throw new Error(`Boş alanda hâlâ ipucu çiziliyor: ${ipucu.content}`);
      }
      // Editör boşluğuna tıklamak en alta yeni satır ekler.
      editor.dispatchEvent(new MouseEvent('click', { bubbles: true, cancelable: true }));
      if (durum.bloklar.length !== 3) throw new Error('Boşluğa tıklamak yeni satır açmadı');
      if (document.activeElement !== editor.children[2].querySelector('.blokIcerik')) {
        throw new Error('Yeni satır yazılabilir değil');
      }
      // Var olan satıra (boş olsa bile) tıklamak yeni satır açmamalı.
      editor.children[0].querySelector('.blokIcerik').dispatchEvent(
        new MouseEvent('click', { bubbles: true, cancelable: true })
      );
      if (durum.bloklar.length !== 3) throw new Error('Var olan satıra tıklamak yeni satır açtı');
      not('İpucu/çerçeve yok; boş zemine tıklama alt satır açıyor, var olan satır açmıyor');
    } finally {
      window.kaydet = gercekKaydet;
      durum.bloklar = oncekiBloklar;
      durum.kirli = false;
      clearTimeout(durum.kaydetZamanlayici);
      editorCiz();
    }
  });

  await guvenli('55-blok-tutamac-menu', 'Üç nokta tutamacı ve blok menüsü', async () => {
    if (durum.mod !== 'not') await sayfaAc(testId, { kaydetOnce: false });
    const oncekiBloklar = durum.bloklar.map((b) => ({ ...b }));
    const gercekKaydet = kaydet;
    window.kaydet = async () => {};
    try {
      durum.bloklar = [{ t: 'p', html: 'bir' }, { t: 'p', html: 'iki' }];
      editorCiz();
      const tut = $('#editor .blok .blokTutamac');
      if (!tut || !tut.querySelector('svg')) throw new Error('Blok tutamacı veya üç nokta ikonu yok');
      const r = tut.getBoundingClientRect();
      tut.dispatchEvent(new MouseEvent('click', {
        bubbles: true, cancelable: true, clientX: r.left, clientY: r.top
      }));
      const kutu = $('#menuKatman .menu:not(.altMenu)');
      if (!kutu) throw new Error('Tutamac menüsü açılmadı');
      const satirlar = [...kutu.querySelectorAll('.oge')].map((el) => el.textContent);
      for (const ad of ['Kopyala', 'Yukarı taşı', 'Aşağı taşı', 'Sil']) {
        if (!satirlar.some((satir) => satir.includes(ad))) throw new Error(`Menüde ${ad} yok`);
      }
      const kopyala = [...kutu.querySelectorAll('.oge')].find((el) => el.textContent.includes('Kopyala'));
      kopyala.click();
      if (durum.bloklar.length !== 3 || duzMetin(durum.bloklar[1].html).trim() !== 'bir') {
        throw new Error('Blok kopyalanmadı');
      }
      not('Üç nokta menüsü açılıyor ve blok kopyalıyor');
    } finally {
      menuKapatEt();
      window.kaydet = gercekKaydet;
      durum.bloklar = oncekiBloklar;
      durum.kirli = false;
      clearTimeout(durum.kaydetZamanlayici);
      editorCiz();
    }
  });

  await guvenli('56-blok-surukleme', 'Tutamacla sürükleyerek sıralama', async () => {
    if (durum.mod !== 'not') await sayfaAc(testId, { kaydetOnce: false });
    const oncekiBloklar = durum.bloklar.map((b) => ({ ...b }));
    const gercekKaydet = kaydet;
    window.kaydet = async () => {};
    try {
      durum.bloklar = [{ t: 'p', html: 'A' }, { t: 'p', html: 'B' }, { t: 'p', html: 'C' }];
      editorCiz();
      const tut = editor.children[0].querySelector('.blokTutamac');
      const veri = {
        types: [], effectAllowed: '', dropEffect: '',
        setData(tur) { if (!this.types.includes(tur)) this.types.push(tur); },
        getData() { return ''; }
      };
      const olay = (tur, nokta) => {
        const e = new Event(tur, { bubbles: true, cancelable: true });
        Object.defineProperty(e, 'dataTransfer', { value: veri });
        if (nokta != null) Object.defineProperty(e, 'clientY', { value: nokta });
        return e;
      };
      tut.dispatchEvent(olay('dragstart'));
      const hedef = editor.children[2];
      const kutu = hedef.getBoundingClientRect();
      const alt = kutu.bottom + 2;
      hedef.dispatchEvent(olay('dragover', alt));
      hedef.dispatchEvent(olay('drop', alt));
      const sira = durum.bloklar.map((b) => duzMetin(b.html).trim()).join(',');
      if (sira !== 'B,C,A') throw new Error(`Sürükleme sırası yanlış: ${sira}`);
      not('Tutamaç sürüklenerek bloklar yeniden sıralandı');
    } finally {
      suruklemeyiTemizle();
      window.kaydet = gercekKaydet;
      durum.bloklar = oncekiBloklar;
      durum.kirli = false;
      clearTimeout(durum.kaydetZamanlayici);
      editorCiz();
    }
  });

  await guvenli('57-cift-tik-tam-ekran', 'Başlıkta çift tık tam ekranı açıyor', async () => {
    const gercekGonder = window.pencereGonder;
    const cagrilar = [];
    window.pencereGonder = (eylem) => cagrilar.push(eylem);
    try {
      $('#baslik').dispatchEvent(new MouseEvent('dblclick', { bubbles: true, cancelable: true }));
      if (!cagrilar.includes('tamEkran')) {
        throw new Error(`Çift tık tamEkran yerine ${cagrilar.join(',') || 'komutsuz'} gönderdi`);
      }
      not('Başlıkta çift tık tam ekranı açıyor');
    } finally {
      window.pencereGonder = gercekGonder;
    }
  });

  await guvenli('58-secim-satir-acmiyor', 'Sürükleyerek seçim yeni satır açmıyor', async () => {
    if (durum.mod !== 'not') await sayfaAc(testId, { kaydetOnce: false });
    const oncekiBloklar = durum.bloklar.map((b) => ({ ...b }));
    const gercekKaydet = kaydet;
    window.kaydet = async () => {};
    const pointer = (hedef, x, y) => {
      const init = { bubbles: true, cancelable: true, clientX: x, clientY: y };
      const e = typeof PointerEvent === 'function'
        ? new PointerEvent('pointerdown', init)
        : new MouseEvent('pointerdown', init);
      hedef.dispatchEvent(e);
    };
    try {
      durum.bloklar = [{ t: 'p', html: 'birinci' }, { t: 'p', html: 'ikinci' }];
      editorCiz();
      const alan = $('#editor .blokIcerik');
      const dugum = alan.firstChild;
      pointer(alan, 10, 10);
      const aralik = document.createRange();
      aralik.setStart(dugum, 0);
      aralik.setEnd(dugum, 3);
      const secim = window.getSelection();
      secim.removeAllRanges();
      secim.addRange(aralik);
      // Seçim sürüklemesi boş zeminde bitse bile satır eklenmemeli.
      editor.dispatchEvent(new MouseEvent('click', {
        bubbles: true, cancelable: true, clientX: 300, clientY: 300
      }));
      if (durum.bloklar.length !== 2) throw new Error('Seçim sırasında yeni satır açıldı');
      if (secim.toString() !== 'bir') throw new Error('Seçim kayboldu');
      // Seçimsiz olsa bile boş zeminde sürükleme yapıldıysa satır açılmaz.
      secim.removeAllRanges();
      pointer(editor, 10, 10);
      editor.dispatchEvent(new MouseEvent('click', {
        bubbles: true, cancelable: true, clientX: 90, clientY: 10
      }));
      if (durum.bloklar.length !== 2) throw new Error('Sürükleme sonrası yeni satır açıldı');
      not('Sürükleyerek seçim ve sürükleme yeni satır açmıyor');
    } finally {
      window.kaydet = gercekKaydet;
      durum.bloklar = oncekiBloklar;
      durum.kirli = false;
      clearTimeout(durum.kaydetZamanlayici);
      editorCiz();
    }
  });

  let tasimaId = null;
  await guvenli('59-kaydet-adlandir-gorsel', 'Kayıt ve adlandırmadan sonra görsel aynı sayfada kalıyor', async () => {
    const r = await cagir('yeni', { ustKlasor: null, ad: 'GÖRSEL TAŞIMA DENEMESİ', markdown: '# Görsel taşıma\n' });
    tasimaId = r.id;
    const cv = document.createElement('canvas');
    cv.width = 120; cv.height = 80;
    const cx = cv.getContext('2d');
    cx.fillStyle = '#3b82c4'; cx.fillRect(0, 0, 120, 80);
    cx.fillStyle = '#fff'; cx.font = 'bold 18px sans-serif'; cx.fillText('TAŞIMA', 12, 44);
    const g = await cagir('gorselKaydet', {
      id: tasimaId, veriUrl: cv.toDataURL('image/png'), ad: 'tasima.png', bolumBasligi: 'Görsel taşıma'
    });
    const kayit = await cagir('kaydet', {
      id: tasimaId,
      govde: `# Görsel taşıma\n\n![taşıma](${g.yol})\n`,
      ustbilgi: {},
      otomatikAd: false
    });
    if (kayit.id !== tasimaId) throw new Error('Kayıt sayfa kimliğini değiştirdi');
    const degisen = await cagir('yenidenAdlandir', { id: tasimaId, ad: 'GÖRSEL TAŞIMA SONUÇ' });
    if (!degisen.id || degisen.id === tasimaId) throw new Error('Adlandırma yeni kimlik döndürmedi');
    tasimaId = degisen.id;
    await sayfaAc(tasimaId, { kaydetOnce: false });
    const s = await cagir('sayfa', { id: tasimaId });
    const yol = Object.keys(s.gorseller || {}).find((k) => k.includes('Görseller/'));
    if (!yol) throw new Error('Adlandırılmış sayfanın görseli bulunamadı');
    if (!s.govde.includes(yol)) throw new Error('Görsel yolu yeni sayfada korunmadı');
    const html = await bloklariHtml(markdownBloklara(s.govde));
    if (html.includes('http://nd.dosya')) throw new Error('HTML çıktısında uygulama görsel adresi kaldı');
    if (!html.includes('data:image/png;base64,')) throw new Error('Taşınan görsel HTML çıktısına gömülmedi');
    const satirIci = markdownBloklara(`önce ![g](${gorselUrl(yol)}) sonra\n`);
    const md = bloklariMarkdown(satirIci);
    if (md.includes('http://nd.dosya')) throw new Error('Satır içi görsel uygulama adresiyle kaydedildi');
    if (!md.includes(yol)) throw new Error('Satır içi görsel sayfa göreli yoluna çevrilmedi');
    not('Görsel kayıt ve adlandırmada doğru sayfaya bağlı kaldı');
  });

  await guvenli('60-yol-haritasi-yenileme', 'Adlandırmadan sonra bellek görsel haritası yenileniyor', async () => {
    if (!tasimaId) throw new Error('Taşıma sayfası oluşturulamadı');
    const oncekiBloklar = JSON.stringify(durum.bloklar);
    const degisen = await cagir('yenidenAdlandir', { id: tasimaId, ad: 'GÖRSEL TAŞIMA SONUÇ 2' });
    tasimaId = degisen.id;
    durum.aktifId = tasimaId;
    await sayfaUstverisiniYenile(tasimaId, { yenidenCiz: false });
    if (JSON.stringify(durum.bloklar) !== oncekiBloklar) throw new Error('Yol yenileme açık metni bozdu');
    const s = await cagir('sayfa', { id: tasimaId });
    const yol = Object.keys(s.gorseller || {}).find((k) => k.includes('Görseller/'));
    const url = gorselUrl(yol);
    const beklenen = `http://nd.dosya/${urlKodla(`${durum.sayfa.klasor}/${yol}`)}`;
    if (url !== beklenen) throw new Error(`Görsel adresi yeni klasöre göre değil: ${url}`);
    const html = await bloklariHtml([{ t: 'gorsel', yol, alt: 'taşıma' }]);
    if (!html.includes('data:image/png;base64,')) throw new Error('Yenilenen haritayla görsel gömülemedi');
    not('Bellek görsel haritası yeni klasöre göre güncellendi');
  });

  await guvenli('61-tasima-temizlik', 'Geçici taşıma sayfası temizleniyor', async () => {
    if (tasimaId) await cagir('sil', { id: tasimaId });
    await sayfaAc(testId, { kaydetOnce: false });
    await agaciYenile(true);
  });

  await guvenli('62-md-aktarim-gorsel', 'Markdown dışa aktarımı görseli dosyanın yanına kopyalıyor', async () => {
    const damga = String(Date.now());
    const dosyaAd = `aktarim-${damga}`;
    const r = await cagir('yeni', {
      ustKlasor: null, ad: `AKTARIM ${damga}`, markdown: '# Aktarım\n'
    });
    await sayfaAc(r.id, { kaydetOnce: false });
    try {
      const cv = document.createElement('canvas');
      cv.width = 90; cv.height = 60;
      const cx = cv.getContext('2d');
      cx.fillStyle = '#c43b6a'; cx.fillRect(0, 0, 90, 60);
      const g = await cagir('gorselKaydet', {
        id: r.id, veriUrl: cv.toDataURL('image/png'), ad: `${dosyaAd}.png`, bolumBasligi: 'Aktarım'
      });
      const govde = `# Aktarım\n\n![aktarım](${g.yol})\n`;
      await cagir('kaydet', { id: r.id, govde, ustbilgi: {}, otomatikAd: false });
      const kaynaklar = markdownGorselKaynaklari(govde);
      const sonuc = await cagir('disaAktar', {
        icerik: govde, onAd: dosyaAd, uzanti: 'md', gorseller: kaynaklar
      });
      if (!sonuc.yol.endsWith(`${dosyaAd}.md`)) throw new Error('Beklenmeyen dışa aktarma yolu');
      const kopya = `_disa_aktarim/${g.yol}`;
      const okunan = await cagir('gorselOku', { yol: kopya });
      if (!okunan.veriUrl || !okunan.veriUrl.startsWith('data:image/png;base64,')) {
        throw new Error('Dışa aktarılan görsel yan klasörde bulunamadı');
      }
      not(`Markdown aktarımında görsel kopyalandı: ${kopya}`);
    } finally {
      await cagir('sil', { id: r.id });
    }
  });

  await guvenli('63-otomatik-ad-sonrasi-tasima', 'Otomatik adlandırma sonrası ağaç işlemi güncel kimliği kullanıyor', async () => {
    const beklenen = `SON BAŞLIK ${Date.now()}`;
    const r = await cagir('yeni', { ustKlasor: null, ad: 'Adsız', markdown: '# İLK BAŞLIK\n' });
    await sayfaAc(r.id, { kaydetOnce: false });
    try {
      durum.bloklar[0].html = beklenen;
      durum.kirli = true;
      durum.surumSayaci = (durum.surumSayaci || 0) + 1;
      const eskiId = durum.aktifId;
      // Kayıt beklerken eski kimlikle gelen taşıma isteği güncel kimliğe
      // yönlendirilmeli; aksi hâlde "Sayfa bulunamadı" hatası oluşur.
      await tasiVeAc(eskiId, '', null);
      if (durum.aktifId === eskiId) throw new Error('Otomatik adlandırma kimliği yenilemedi');
      const s = await cagir('sayfa', { id: durum.aktifId });
      if (!s.ad.startsWith(beklenen)) throw new Error(`Beklenmeyen sayfa adı: ${s.ad}`);
      not('Bekleyen kaydın otomatik adlandırması sonrası taşıma hatasız tamamlandı');
    } finally {
      if (durum.aktifId !== testId) await cagir('sil', { id: durum.aktifId });
      await sayfaAc(testId, { kaydetOnce: false });
      await agaciYenile(true);
    }
  });

  await guvenli('64-bosluklu-gorsel-yolu', 'Boşluklu görsel adı Markdown ve dışa aktarmada korunuyor', async () => {
    const damga = String(Date.now());
    const r = await cagir('yeni', { ustKlasor: null, ad: `BOŞLUK ${damga}`, markdown: '# Boşluk\n' });
    await sayfaAc(r.id, { kaydetOnce: false });
    try {
      const cv = document.createElement('canvas');
      cv.width = 80; cv.height = 50;
      const cx = cv.getContext('2d');
      cx.fillStyle = '#4ba36a'; cx.fillRect(0, 0, 80, 50);
      const g = await cagir('gorselKaydet', {
        id: r.id, veriUrl: cv.toDataURL('image/png'), ad: `görsel ${damga}.png`, bolumBasligi: 'Boşluk'
      });
      if (!g.yol.includes(' ')) throw new Error('Boşluklu dosya adı üretilmedi');
      durum.bloklar = [{
        t: 'p', orta: false,
        html: `önce <img class="satirGorsel" src="${g.url}" alt="g"> sonra`
      }];
      const md = bloklariMarkdown(durum.bloklar);
      const eslesme = md.match(/!\[g\]\(([^)]+)\)/);
      if (!eslesme || eslesme[1].includes(' ')) throw new Error('Görsel yolu Markdown içinde kodlanmadı');
      const geri = markdownBloklara(md);
      if (!geri[0].html.includes('<img')) throw new Error('Kodlanmış görsel yolu geri okunamadı');
      const kaynaklar = markdownGorselKaynaklari(md);
      const beklenen = `${durum.sayfa.klasor}/${g.yol}`;
      if (kaynaklar.length !== 1 || kaynaklar[0].kaynak !== beklenen) {
        throw new Error('Dışa aktarma görsel listesi boşluklu yolu çözemedi');
      }
      await cagir('disaAktar', {
        icerik: md, onAd: `bosluk-${damga}`, uzanti: 'md', gorseller: kaynaklar
      });
      const okunan = await cagir('gorselOku', { yol: `_disa_aktarim/${g.yol}` });
      if (!okunan.veriUrl || !okunan.veriUrl.startsWith('data:image/png;base64,')) {
        throw new Error('Boşluklu görsel dışa aktarıma kopyalanmadı');
      }
      not('Boşluklu görsel yolu kodlandı, geri okundu ve dışa aktarıldı');
    } finally {
      await cagir('sil', { id: r.id });
      await sayfaAc(testId, { kaydetOnce: false });
    }
  });

  await guvenli('65-arka-plan-adlandirma-kimligi', 'Arka planda adlandırılan sayfa eski kimliğiyle açılabiliyor', async () => {
    const baslik = `ARKA PLAN ${Date.now()}`;
    const r = await cagir('yeni', { ustKlasor: null, ad: 'Yeni Sayfa', markdown: '# İLK BAŞLIK\n' });
    await sayfaAc(r.id, { kaydetOnce: false });
    const eski = durum.aktifId;
    try {
      durum.bloklar[0].html = baslik;
      durum.kirli = true;
      durum.surumSayaci = (durum.surumSayaci || 0) + 1;
      // Kaydı kuyruğa alıp beklemeden başka sayfaya geç; otomatik adlandırma
      // arka planda tamamlansın.
      const bekleyen = kaydet();
      await sayfaAc(testId, { kaydetOnce: false });
      await bekleyen;
      const yeni = kimlikCoz(eski);
      if (yeni === eski) throw new Error('Arka plan kaydının yeni kimliği eşlenmedi');
      const s = await cagir('sayfa', { id: yeni });
      if (s.ad !== baslik) throw new Error(`Beklenmeyen sayfa adı: ${s.ad}`);
      await sayfaAc(eski);
      if (durum.aktifId !== yeni) throw new Error('Eski kimlik güncel sayfaya yönlendirilmedi');
      not('Arka plan kaydı sonrası eski kimlik yeni sayfaya çözüldü');
    } finally {
      await cagir('sil', { id: kimlikCoz(eski) });
      durum.idEsleri.delete(eski);
      await sayfaAc(testId, { kaydetOnce: false });
    }
  });

  await guvenli('66-kaydet-donus-degeri', 'Kayıt sonucu kimlik ve durum bilgisi döndürüyor', async () => {
    durum.bloklar[0].html = `KAYIT DÖNÜŞÜ ${Date.now()}`;
    durum.kirli = true;
    durum.surumSayaci = (durum.surumSayaci || 0) + 1;
    const sonuc = await kaydet(true);
    if (!sonuc || sonuc.ok !== true) throw new Error('Kayıt başarı durumu dönmedi');
    if (!sonuc.id || sonuc.id !== durum.aktifId) throw new Error('Kayıt kimliği dönmedi');
    if (!sonuc.mtime) throw new Error('Kayıt zamanı dönmedi');
    not('Kayıt sonucu ok/id/mtime alanlarını taşıyor');
  });

  await guvenli('67-aktarim-uzanti', 'Test modunda dışa aktarma uzantısı iki kez eklenmiyor', async () => {
    const ad = `UZANTI-${Date.now()}.md`;
    const sonuc = await cagir('disaAktar', { icerik: '# Uzantı\n', onAd: ad, uzanti: 'md', gorseller: [] });
    if (!sonuc.yol.endsWith(`/${ad}`)) throw new Error(`Beklenmeyen aktarım yolu: ${sonuc.yol}`);
    not('Uzantı bir kez eklendi');
  });

  await guvenli('68-gorsel-ozel-karakter', 'Özel karakterli görsel yolu ve alt metni korunuyor', async () => {
    const damga = String(Date.now());
    const r = await cagir('yeni', {
      ustKlasor: null, ad: `ÖZEL ${damga}`, markdown: '# Özel\n'
    });
    await sayfaAc(r.id, { kaydetOnce: false });
    try {
      const cv = document.createElement('canvas');
      cv.width = 60; cv.height = 40;
      const cx = cv.getContext('2d');
      cx.fillStyle = '#7b5cc4'; cx.fillRect(0, 0, 60, 40);
      const g = await cagir('gorselKaydet', {
        id: r.id, veriUrl: cv.toDataURL('image/png'),
        ad: `a%20 (${damga}).png`, bolumBasligi: 'Özel'
      });
      const md = bloklariMarkdown([{ t: 'gorsel', yol: g.yol, alt: 'a]b', w: null, h: null }]);
      const geri = markdownBloklara(md);
      if (!geri.length || geri[0].t !== 'gorsel') throw new Error('Görsel bloğu geri okunamadı');
      if (geri[0].alt !== 'a]b') throw new Error(`Alt metni bozuldu: ${geri[0].alt}`);
      const kaynaklar = markdownGorselKaynaklari(md);
      const beklenen = `${durum.sayfa.klasor}/${g.yol}`;
      if (kaynaklar.length !== 1 || kaynaklar[0].kaynak !== beklenen) {
        throw new Error('Görsel kaynağı tek kez çözülmedi');
      }
      await cagir('disaAktar', {
        icerik: md, onAd: `ozel-${damga}.md`, uzanti: 'md', gorseller: kaynaklar
      });
      const okunan = await cagir('gorselOku', { yol: `_disa_aktarim/${g.yol}` });
      if (!okunan.veriUrl || !okunan.veriUrl.startsWith('data:image/png;base64,')) {
        throw new Error('Özel karakterli görsel kopyalanmadı');
      }
      not('Özel karakterli yol ve kaçışlı alt metin korundu');
    } finally {
      await cagir('sil', { id: r.id });
      await sayfaAc(testId, { kaydetOnce: false });
    }
  });

  await guvenli('69-temiz-sayfa-son-acilanlar', 'Temiz sayfa açılışı son açılanlar listesini güncelliyor', async () => {
    const r = await cagir('yeni', { ustKlasor: null, ad: `SON ACILAN ${Date.now()}`, markdown: '# Geçici\n' });
    await sayfaAc(r.id, { kaydetOnce: false });
    try {
      await sayfaAc(testId, { kaydetOnce: false });
      await agaciYenile(true);
      if (!durum.sonAcilanlar.length || durum.sonAcilanlar[0].id !== testId) {
        throw new Error('Son açılanlar listesi güncellenmedi');
      }
      not('Temiz açılış son açılanlara işlendi');
    } finally {
      await cagir('sil', { id: r.id });
      await sayfaAc(testId, { kaydetOnce: false });
    }
  });

  await guvenli('70-ana-sayfa-bul-kapat', 'Ana sayfaya dönünce bul çubuğu kapanıyor', async () => {
    await sayfaAc(testId, { kaydetOnce: false });
    bulCubuguAc();
    if (!bulKutusu || !bulKutusu.classList.contains('acik')) throw new Error('Bul çubuğu açılmadı');
    await anaSayfayaDon();
    if (bulKutusu.classList.contains('acik')) throw new Error('Bul çubuğu açık kaldı');
    if (durum.bul.sorgu || durum.bul.araliklar.length) throw new Error('Arama durumu temizlenmedi');
    not('Bul çubuğu ve vurgular ana sayfada kapatıldı');
  });

  await guvenli('71-kod-ici-baglanti-koruma', 'Yeniden adlandırma kod örneklerindeki bağlantıları değiştirmiyor', async () => {
    const damga = String(Date.now());
    const eskiAd = `KODLINK ${damga}`;
    const yeniAd = `YENI KODLINK ${damga}`;
    const r = await cagir('yeni', { ustKlasor: null, ad: eskiAd, markdown: '# Kaynak\n' });
    const hedef = await cagir('yeni', {
      ustKlasor: null, ad: `ORNEK ${damga}`,
      markdown: `# Örnek\n\n[[${eskiAd}]]\n\n\`\`\`\n[[${eskiAd}]]\n\`\`\`\n\nSatır içi \`[[${eskiAd}]]\` örnek.\n`
    });
    let yenilenenId = r.id;
    try {
      const yenilenen = await cagir('yenidenAdlandir', { id: r.id, ad: yeniAd });
      yenilenenId = yenilenen.id;
      const s = await cagir('sayfa', { id: hedef.id });
      const sayisi = (metin, parca) => metin.split(parca).length - 1;
      if (sayisi(s.govde, `[[${eskiAd}]]`) !== 2) throw new Error('Kod örnekleri değiştirildi');
      if (sayisi(s.govde, `[[${yeniAd}]]`) !== 1) throw new Error('Gerçek bağlantı yenilenmedi');
      not('Kod içi örnekler korunup gerçek bağlantı yenilendi');
    } finally {
      await cagir('sil', { id: hedef.id });
      await cagir('sil', { id: yenilenenId });
      await sayfaAc(testId, { kaydetOnce: false });
    }
  });

  await guvenli('72-wikilink-sonrasi-html', '[[ seçiminden sonraki biçimlendirme korunuyor', async () => {
    await sayfaAc(testId, { kaydetOnce: false });
    const alan = $$('#editor [contenteditable="true"]').find((el) => el.classList.contains('blokIcerik'));
    if (!alan) throw new Error('Düzenlenebilir blok yok');
    try {
      alan.innerHTML = '[[<strong>sonra</strong><br>ikinci satır';
      const aralik = document.createRange();
      aralik.setStart(alan.firstChild, 2);
      aralik.collapse(true);
      const sec = window.getSelection();
      sec.removeAllRanges();
      sec.addRange(aralik);
      alan.focus();
      baglantiEkle(alan, 'KULLANIM KILAVUZU');
      if (!alan.querySelector('strong')) throw new Error('Kalın metin silindi');
      if (!alan.querySelector('br')) throw new Error('Satır kırılması silindi');
      if (!alan.textContent.includes('ikinci satır')) throw new Error('Sonraki metin silindi');
      not('Wiki bağlantısı sonrası HTML korundu');
    } finally {
      await sayfaAc(testId, { kaydetOnce: false });
    }
  });

  await guvenli('73-koyu-html-baglanti-rengi', 'Koyu temada HTML bağlantı rengi doğru', async () => {
    await sayfaAc(testId, { kaydetOnce: false });
    const oncekiTema = durum.tema;
    try {
      temaDegistir(1);
      const html = await htmlAktarimiUret();
      if (!html.includes('a{color:#8fb8eb}')) throw new Error('Koyu bağlantı rengi uygulanmadı');
      not('Koyu tema bağlantı rengi HTML çıktısında');
    } finally {
      temaDegistir(oncekiTema);
    }
  });

  await guvenli('74-modal-dinleyici-temizligi', 'Modal dış tıklama dinleyicisi birikmiyor', async () => {
    const katman = $('#modalKatman');
    const orijinalEkle = katman.addEventListener.bind(katman);
    const orijinalCikar = katman.removeEventListener.bind(katman);
    let eklenen = 0;
    let cikarilan = 0;
    katman.addEventListener = function (tip, fn, secenekler) {
      if (tip === 'pointerdown') eklenen++;
      return orijinalEkle(tip, fn, secenekler);
    };
    katman.removeEventListener = function (tip, fn, secenekler) {
      if (tip === 'pointerdown') cikarilan++;
      return orijinalCikar(tip, fn, secenekler);
    };
    try {
      for (let i = 0; i < 3; i++) {
        const m = modalAc({ baslik: `Denetim ${i}` });
        m.kapat();
      }
      if (eklenen !== cikarilan) throw new Error(`Dinleyici sızıntısı: ${eklenen} ekleme / ${cikarilan} çıkarma`);
      not('Modal dinleyicileri her kapanışta temizleniyor');
    } finally {
      delete katman.addEventListener;
      delete katman.removeEventListener;
      if (durum.aktifModal) durum.aktifModal.kapat();
    }
  });

  await guvenli('75-kod-bloku-tekrarlama-matrisi', 'Kod bloklarında yazma, yeniden çizim ve kayıt turu tekrarlama yapmıyor', async () => {
    const damga = String(Date.now());
    const varyasyonlar = [
      { ad: 'sade', dil: '', govde: 'alfa\nbeta' },
      { ad: 'js', dil: 'js', govde: 'const x = "a:b"; // yorum\nif (x) { return 42; }' },
      { ad: 'bos-satir', dil: '', govde: 'birinci\n\nucuncu' },
      { ad: 'ozel', dil: 'python', govde: 'x = "a\\\\b"\nprint(f"${x} çğıöşü")' },
      { ad: 'turkce', dil: '', govde: 'Türkçe çğıöşü\nİkinci çizgi' },
      { ad: 'backtick', dil: 'bash', govde: ['echo `komut`', 'echo "tırnak"'].join('\n') },
      { ad: 'center-etiketi', dil: '', govde: '<center>kod</center>' },
      { ad: 'ic-cit', dil: '', govde: ['<center>kod</center>', '```', 'son'].join('\n') }
    ];
    for (let i = 0; i < varyasyonlar.length; i++) {
      const v = varyasyonlar[i];
      let cit = '```';
      while (v.govde.includes(cit)) cit += '`';
      const markdown = `# Kod ${v.ad}\n\n${cit}${v.dil}\n${v.govde}\n${cit}\n`;
      const r = await cagir('yeni', { ustKlasor: null, ad: `KOD MATRIS ${damga} ${i}`, markdown });
      try {
        await sayfaAc(r.id, { kaydetOnce: false });
        const pre = $('#editor pre.kodIcerik');
        const b = durum.bloklar.find((blok) => blok.t === 'kod');
        if (!pre || !b) throw new Error(`${v.ad}: kod bloğu çizilmedi`);
        if (preMetni(pre) !== v.govde) throw new Error(`${v.ad}: ilk çizim farklı`);
        if (b.metin !== v.govde) throw new Error(`${v.ad}: model ilk değeri farklı`);

        const aralik = document.createRange();
        aralik.selectNodeContents(pre);
        aralik.collapse(false);
        const sec = window.getSelection();
        sec.removeAllRanges();
        sec.addRange(aralik);
        pre.focus();

        document.execCommand('insertText', false, 'X');
        const beklenen1 = `${v.govde}X`;
        if (preMetni(pre) !== beklenen1) throw new Error(`${v.ad}: yazma sonrası DOM tekrarlı`);
        if (b.metin !== beklenen1) throw new Error(`${v.ad}: yazma sonrası model tekrarlı`);

        document.execCommand('insertText', false, '\nYENI');
        const beklenen2 = `${beklenen1}\nYENI`;
        if (preMetni(pre) !== beklenen2) throw new Error(`${v.ad}: çok satırlı yazma DOM tekrarlı`);
        if (b.metin !== beklenen2) throw new Error(`${v.ad}: çok satırlı yazma model tekrarlı`);

        await kaydet(true);
        const s = await cagir('sayfa', { id: r.id });
        if (s.govde.split(beklenen2).length - 1 !== 1) throw new Error(`${v.ad}: kayıtta içerik tekrarlandı`);
        await sayfaAc(r.id, { kaydetOnce: false });
        const pre2 = $('#editor pre.kodIcerik');
        const b2 = durum.bloklar.find((blok) => blok.t === 'kod');
        if (!pre2 || preMetni(pre2) !== beklenen2) throw new Error(`${v.ad}: yeniden açılış DOM tekrarlı`);
        if (!b2 || b2.metin !== beklenen2) throw new Error(`${v.ad}: yeniden açılış model tekrarlı`);
      }
      finally {
        await cagir('sil', { id: r.id });
      }
    }
    await sayfaAc(testId, { kaydetOnce: false });
    not('8 kod bloku varyasyonu DOM, model, kayıt ve yeniden açılışta birebir');
  });

  await guvenli('76-kod-bloku-yeniden-cizim', 'Tema, dil, geri al ve yinele kod bloğunu çoğaltmıyor', async () => {
    const r = await cagir('yeni', {
      ustKlasor: null,
      ad: `KOD YENIDEN CIZIM ${Date.now()}`,
      markdown: '# Kod\n\n```\nconst alfa = 1;\nreturn beta;\n```\n'
    });
    const beklenen = 'const alfa = 1;\nreturn beta;';
    try {
      await sayfaAc(r.id, { kaydetOnce: false });
      const ok = () => {
        const pre = $('#editor pre.kodIcerik');
        if (!pre) throw new Error('Kod bloğu çizilmedi');
        const b = durum.bloklar.find((blok) => blok.t === 'kod');
        if (preMetni(pre) !== beklenen) throw new Error(`DOM tekrarlandı: ${JSON.stringify(preMetni(pre))}`);
        if (!b || b.metin !== beklenen) throw new Error('Model değeri değişti');
        return pre;
      };
      ok();

      const oncekiTema = durum.tema;
      temaDegistir(1);
      ok();
      temaDegistir(oncekiTema);
      ok();

      let pre = ok();
      const b = durum.bloklar.find((blok) => blok.t === 'kod');
      b.dil = 'js';
      kodVurgulaUygula(pre, false, 'js');
      if (!pre.querySelector('.kod-token')) throw new Error('Dil vurgusu kayboldu');
      ok();

      anlikAl();
      pre = ok();
      const aralik = document.createRange();
      aralik.selectNodeContents(pre);
      aralik.collapse(false);
      const sec = window.getSelection();
      sec.removeAllRanges();
      sec.addRange(aralik);
      pre.focus();
      document.execCommand('insertText', false, 'X');
      if (preMetni($('#editor pre.kodIcerik')) !== `${beklenen}X`) throw new Error('Yazma sonrası çoğaltma');

      geriAl();
      ok();
      ileriAl();
      if (preMetni($('#editor pre.kodIcerik')) !== `${beklenen}X`) throw new Error('Yineleme sonrası çoğaltma');
      not('Tema/dil/geri-al/yinele sırasında kod bloğu birebir kaldı');
    }
    finally {
      await cagir('sil', { id: r.id });
      await sayfaAc(testId, { kaydetOnce: false });
    }
  });

  await guvenli('77-markdown-cikti-tekrarlama', 'Markdown ve HTML çıktıları kod içeriğini bir kez yazıyor', async () => {
    const govde = ['const x = "a:b";', 'if (x) { return 42; }'].join('\n');
    const r = await cagir('yeni', {
      ustKlasor: null,
      ad: `KOD CIKTI ${Date.now()}`,
      markdown: `# Çıktı\n\n\`\`\`js\n${govde}\n\`\`\`\n`
    });
    try {
      await sayfaAc(r.id, { kaydetOnce: false });
      const md = bloklariMarkdown(durum.bloklar);
      if (md.split(govde).length - 1 !== 1) throw new Error('Markdown çıktısında kod tekrarlandı');
      const html = await htmlAktarimiUret();
      if (html.split(kac(govde)).length - 1 !== 1) throw new Error('HTML çıktısında kod tekrarlandı');
      not('Markdown ve HTML çıktılarında kod bir kez');
    }
    finally {
      await cagir('sil', { id: r.id });
      await sayfaAc(testId, { kaydetOnce: false });
    }
  });

  await guvenli('78-satir-ici-kod-matrisi', 'Satır içi kod gidiş-dönüşte çoğalmıyor', async () => {
    const parcalar = [
      '`alpha`',
      'once `beta` sonra',
      '`çğıöşü`',
      '`x=1`',
      '`**yildiz**`',
      '`bir` ve `iki`'
    ];
    const damga = String(Date.now());
    for (let i = 0; i < parcalar.length; i++) {
      const parca = parcalar[i];
      const r = await cagir('yeni', {
        ustKlasor: null,
        ad: `SATIR ICI KOD ${damga} ${i}`,
        markdown: `# Satır içi\n\n${parca}\n`
      });
      try {
        await sayfaAc(r.id, { kaydetOnce: false });
        const ilk = bloklariMarkdown(durum.bloklar);
        if (ilk.split(parca).length - 1 !== 1) throw new Error(`${parca}: ilk markdown çoğaltıldı`);
        await kaydet(true);
        const s = await cagir('sayfa', { id: r.id });
        if (s.govde.split(parca).length - 1 !== 1) throw new Error(`${parca}: kayıtlı markdown çoğaltıldı`);
        await sayfaAc(r.id, { kaydetOnce: false });
        const geri = bloklariMarkdown(durum.bloklar);
        if (geri.split(parca).length - 1 !== 1) throw new Error(`${parca}: yeniden açılışta çoğaltıldı`);
      }
      finally {
        await cagir('sil', { id: r.id });
      }
    }
    await sayfaAc(testId, { kaydetOnce: false });
    not('6 satır içi kod varyasyonu markdown turunda birebir');
  });

  await guvenli('79-ortali-cok-satir-turleri', 'Ortalanmış çok satırlı bloklar gidiş-dönüşte bozulmuyor', async () => {
    const damga = String(Date.now());
    const markdown = [
      '<center># Ortalı Başlık</center>',
      '',
      '<center>ilk satır</center>',
      '<center>ikinci satır</center>',
      '',
      '> <center>alıntı bir</center>',
      '> <center>alıntı iki</center>',
      '',
      '> [!⚠ sarı] <center>uyarı bir</center>',
      '> <center>uyarı iki</center>',
      '',
      '- <center>madde bir</center>',
      '- [x] <center>görev bir</center>',
      ''
    ].join('\n');
    const r = await cagir('yeni', { ustKlasor: null, ad: `ORTALI MATRIS ${damga}`, markdown });
    try {
      await sayfaAc(r.id, { kaydetOnce: false });
      const h = durum.bloklar.find((b) => b.t === 'h' && b.html.includes('Ortalı'));
      if (!h || h.orta !== true) throw new Error('Ortalanmış başlık orta bayrağını kaybetti');
      const p = durum.bloklar.find((b) => b.t === 'p' && b.html.includes('ilk satır'));
      if (!p || !p.orta || p.html !== 'ilk satır<br>ikinci satır') throw new Error(`Ortalanmış paragraf bozuldu: ${JSON.stringify(p && p.html)}`);
      const q = durum.bloklar.find((b) => b.t === 'alinti');
      if (!q || !q.orta || q.html !== 'alıntı bir<br>alıntı iki') throw new Error('Ortalanmış alıntı bozuldu');
      const u = durum.bloklar.find((b) => b.t === 'uyari');
      if (!u || !u.orta || u.html !== 'uyarı bir<br>uyarı iki') throw new Error('Ortalanmış uyarı bozuldu');
      const m = durum.bloklar.find((b) => b.t === 'madde');
      if (!m || !m.orta || m.html !== 'madde bir') throw new Error('Ortalanmış madde bozuldu');
      const g = durum.bloklar.find((b) => b.t === 'gorev');
      if (!g || !g.orta || g.html !== 'görev bir') throw new Error('Ortalanmış görev bozuldu');
      if (JSON.stringify(durum.bloklar).includes('&lt;center&gt;')) throw new Error('center etiketi düz metne kaçtı');

      const md1 = bloklariMarkdown(durum.bloklar);
      if (md1.includes('</center><br><center>')) throw new Error('Eski çoklu sarmalayıcı geri geldi');
      if (md1.split('<center>ilk satır</center>').length - 1 !== 1) throw new Error('Paragraf satırı markdown çıktısında tekrarlandı');
      await kaydet(true);
      const s = await cagir('sayfa', { id: r.id });
      if (s.govde.replace(/\r\n/g, '\n') !== md1) throw new Error('Kayıtlı markdown yeniden üretilen çıktıyla aynı değil');

      await sayfaAc(r.id, { kaydetOnce: false });
      const md2 = bloklariMarkdown(durum.bloklar);
      if (md2 !== md1) throw new Error('Yeniden açılıştan sonra markdown değişti');
      await kaydet(true);
      const s2 = await cagir('sayfa', { id: r.id });
      if (s2.govde.replace(/\r\n/g, '\n') !== md1) throw new Error('İkinci kayıt turunda markdown değişti');
      const html = await htmlAktarimiUret();
      if (html.includes('&lt;center&gt;')) throw new Error('HTML çıktısında kaçmış center etiketi var');
      not('Ortalanmış başlık/paragraf/alıntı/uyarı/madde/görev iki kayıt turunda birebir');
    }
    finally {
      await cagir('sil', { id: r.id });
      await sayfaAc(testId, { kaydetOnce: false });
    }
  });

  await guvenli('80-tablo-boru-hucre', 'Tablo hücresindeki | ayırıcıyı bölünmüyor', async () => {
    const damga = String(Date.now());
    const varyasyonlar = [
      ['A|B', 'C'],
      ['|B', 'C'],
      ['A|', 'C'],
      ['A||B', 'C'],
      ['x\\|y', 'z'],
      ['çğı|öşü', 'son'],
      ['<code>a|b</code>', 'C']
    ];
    for (let i = 0; i < varyasyonlar.length; i++) {
      const beklenen = varyasyonlar[i];
      const oncekiBloklar = durum.bloklar;
      let md;
      try {
        durum.bloklar = [{ t: 'tablo', satirlar: [['Sütun 1', 'Sütun 2'], beklenen] }];
        md = bloklariMarkdown(durum.bloklar);
      }
      finally {
        durum.bloklar = oncekiBloklar;
      }
      const r = await cagir('yeni', { ustKlasor: null, ad: `TABLO BORU ${damga} ${i}`, markdown: md });
      try {
        await sayfaAc(r.id, { kaydetOnce: false });
        const tablo = durum.bloklar.find((b) => b.t === 'tablo');
        if (!tablo) throw new Error(`${i}: tablo okunamadı`);
        if (JSON.stringify(tablo.satirlar[1]) !== JSON.stringify(beklenen)) throw new Error(`${i}: hücreler bölündü: ${JSON.stringify(tablo.satirlar[1])}`);
        if (bloklariMarkdown(durum.bloklar) !== md) throw new Error(`${i}: markdown turu değişti`);
        await kaydet(true);
        const s = await cagir('sayfa', { id: r.id });
        if (s.govde.replace(/\r\n/g, '\n') !== md) throw new Error(`${i}: kayıtlı markdown değişti`);
        await sayfaAc(r.id, { kaydetOnce: false });
        const tablo2 = durum.bloklar.find((b) => b.t === 'tablo');
        if (!tablo2 || JSON.stringify(tablo2.satirlar[1]) !== JSON.stringify(beklenen)) throw new Error(`${i}: yeniden açılışta hücreler bölündü`);
        const html = await htmlAktarimiUret();
        if (!html.includes(beklenen[0].replace(/<[^>]+>/g, ''))) throw new Error(`${i}: HTML çıktısında hücre metni yok`);
      }
      finally {
        await cagir('sil', { id: r.id });
      }
    }
    await sayfaAc(testId, { kaydetOnce: false });
    not('7 tablo hücresi varyasyonu ayırıcı, kayıt ve yeniden açılışta birebir');
  });

  await guvenli('81-markdown-kacis-baganti-matrisi', 'Markdown kaçışları, bağlantılar ve inline kod birebir dönüşüyor', async () => {
    const damga = String(Date.now());
    const markdown = [
      '\\# Kaçışlı Başlık',
      '\\- kaçışlı madde',
      '\\> kaçışlı alıntı',
      '\\| kaçışlı boru',
      '__kalın__',
      '[s](https://x.tld) https://y.tld [m](mailto:a@b.c) [k](javascript:alert(1))',
      '[[KILAVUZ|Kılavuz bağlantısı]]',
      '<punto=20>Büyük punto</punto>',
      '```a``b```',
      ''
    ].join('\n');
    const r = await cagir('yeni', { ustKlasor: null, ad: `KACIS MATRIS ${damga}`, markdown });
    try {
      await sayfaAc(r.id, { kaydetOnce: false });
      if (durum.bloklar.some((b) => b.t === 'h' || b.t === 'madde' || b.t === 'alinti' || b.t === 'tablo')) throw new Error('Kaçışlı satır blok türüne dönüştü');
      const p = durum.bloklar.find((b) => b.t === 'p' && b.html.includes('Kaçışlı Başlık'));
      if (!p || !p.html.includes('<b>kalın</b>')) throw new Error('Kaçışlı metin veya __kalın__ çözülmedi');
      const baglantilar = $$('#editor a[target="_blank"][rel="noopener"]');
      if (baglantilar.length !== 3) throw new Error(`Beklenen 3 güvenli bağlantı, bulunan ${baglantilar.length}`);
      if ($$('#editor a[target="_blank"]').some((a) => (a.href || '').startsWith('javascript:'))) throw new Error('javascript: bağlantı üretildi');
      const wiki = $('#editor a.sayfa-baglantisi[data-hedef="KILAVUZ"]');
      if (!wiki || wiki.textContent !== 'Kılavuz bağlantısı') throw new Error('Wiki bağlantısı etiketi bozuldu');
      if (!$('#editor .punto[data-punto="20"]')) throw new Error('Punto etiketi okunamadı');
      if (![...$$('#editor code')].some((c) => c.textContent === 'a``b')) throw new Error('Çift backtick inline kod bölündü');
      const md1 = bloklariMarkdown(durum.bloklar);
      if (!md1.includes('**kalın**') || md1.includes('__kalın__')) throw new Error('Kalın yazı geri yazımda bozuldu');
      await kaydet(true);
      await sayfaAc(r.id, { kaydetOnce: false });
      if (bloklariMarkdown(durum.bloklar) !== md1) throw new Error('Markdown turu kararsız');
      not('Kaçış, bağlantı, punto, wiki ve inline kod matrisi birebir');
    }
    finally {
      await cagir('sil', { id: r.id });
      await sayfaAc(testId, { kaydetOnce: false });
    }
  });

  await guvenli('82-cit-ve-center-matrisi', 'Çit uzunluğu ve <center> sarmalayıcıları veriyi koruyor', async () => {
    const damga = String(Date.now());
    const r1 = await cagir('yeni', {
      ustKlasor: null,
      ad: `CIT CENTER ${damga}`,
      markdown: [
        '<center>```js',
        '<center>x</center>',
        '```',
        '<center>sonraki</center>',
        '',
        '<center>a</center>',
        '<center></center>',
        '<center>b</center>',
        '',
        '<center>bir</center><br><center>iki</center>',
        ''
      ].join('\n')
    });
    try {
      await sayfaAc(r1.id, { kaydetOnce: false });
      const kod = durum.bloklar.find((b) => b.t === 'kod');
      if (!kod || kod.dil !== 'js' || kod.metin !== '<center>x</center>' || kod.orta !== true) throw new Error('Center ile sarılmış çit yanlış okundu');
      const sonraki = durum.bloklar.find((b) => b.t === 'p' && b.html === 'sonraki');
      if (!sonraki || !sonraki.orta) throw new Error('Çitten sonraki ortalanmış paragraf bozuldu');
      const boslu = durum.bloklar.find((b) => b.t === 'p' && b.html === 'a<br><br>b');
      if (!boslu || !boslu.orta) throw new Error('Ortalanmış paragraftaki boş satır kayboldu');
      const eski = durum.bloklar.find((b) => b.t === 'p' && b.html === 'bir<br>iki');
      if (!eski || !eski.orta) throw new Error('Eski </center><br><center> biçimi okunamadı');
      const md1 = bloklariMarkdown(durum.bloklar);
      if (!md1.includes('```js {center}')) throw new Error('Kod orta bayrağı yazılmadı');
      await kaydet(true);
      await sayfaAc(r1.id, { kaydetOnce: false });
      if (bloklariMarkdown(durum.bloklar) !== md1) throw new Error('Center turu kararsız');
      const html = await htmlAktarimiUret();
      if (!html.includes('text-align:center')) throw new Error('HTML çıktısında ortalanma yok');
      const htmlMetin = html.replace(/<pre[\s\S]*?<\/pre>/g, '');
      if (htmlMetin.includes('&lt;center&gt;')) throw new Error('HTML çıktısında kaçmış center etiketi var');
    }
    finally {
      await cagir('sil', { id: r1.id });
    }

    const r2 = await cagir('yeni', {
      ustKlasor: null,
      ad: `UZUN CIT ${damga}`,
      markdown: '````\n<center>kod</center>\n```\nson\n````\n'
    });
    try {
      await sayfaAc(r2.id, { kaydetOnce: false });
      const kod2 = durum.bloklar.find((b) => b.t === 'kod');
      if (!kod2 || kod2.metin !== '<center>kod</center>\n```\nson') throw new Error('İç çit kapanış sanıldı');
      if (durum.bloklar.some((b) => b.t === 'p' && b.html === 'son')) throw new Error('Kod içi satır paragraf oldu');
      await kaydet(true);
      await sayfaAc(r2.id, { kaydetOnce: false });
      const kod3 = durum.bloklar.find((b) => b.t === 'kod');
      if (!kod3 || kod3.metin !== '<center>kod</center>\n```\nson') throw new Error('Uzun çit yeniden açılışta bozuldu');
    }
    finally {
      await cagir('sil', { id: r2.id });
    }
    await sayfaAc(testId, { kaydetOnce: false });
    not('Center sarmalı, boş satır, eski biçim ve uzun çit birebir');
  });

  await guvenli('83-tablo-hizalama-bos-hucre', 'Tablo hizalaması ve boş hücreler tur boyunca korunuyor', async () => {
    const damga = String(Date.now());
    const varyasyonlar = [
      { satirlar: [['Sütun 1', 'Sütun 2'], ['', 'x']], hizalar: ['sol', 'sag'] },
      { satirlar: [['Sütun 1', 'Sütun 2'], ['x', '']], hizalar: ['ortala', null] },
      { satirlar: [['Sütun 1', 'Sütun 2'], ['<code>\\</code>', 'x']] },
      { satirlar: [['Sütun 1', 'Sütun 2'], ['<code>a``b</code>', 'x']] }
    ];
    for (let i = 0; i < varyasyonlar.length; i++) {
      const v = varyasyonlar[i];
      const oncekiBloklar = durum.bloklar;
      let md;
      try {
        durum.bloklar = v.hizalar
          ? [{ t: 'tablo', satirlar: v.satirlar, hizalar: v.hizalar }]
          : [{ t: 'tablo', satirlar: v.satirlar }];
        md = bloklariMarkdown(durum.bloklar);
      }
      finally {
        durum.bloklar = oncekiBloklar;
      }
      const r = await cagir('yeni', { ustKlasor: null, ad: `TABLO HIZA ${damga} ${i}`, markdown: md });
      try {
        await sayfaAc(r.id, { kaydetOnce: false });
        const tablo = durum.bloklar.find((b) => b.t === 'tablo');
        if (!tablo || JSON.stringify(tablo.satirlar[1]) !== JSON.stringify(v.satirlar[1])) throw new Error(`${i}: hücreler bozuldu`);
        if (v.hizalar && JSON.stringify(tablo.hizalar) !== JSON.stringify(v.hizalar)) throw new Error(`${i}: hizalama kayboldu`);
        if (bloklariMarkdown(durum.bloklar) !== md) throw new Error(`${i}: markdown turu değişti`);
        await kaydet(true);
        await sayfaAc(r.id, { kaydetOnce: false });
        const tablo2 = durum.bloklar.find((b) => b.t === 'tablo');
        if (!tablo2 || JSON.stringify(tablo2.satirlar[1]) !== JSON.stringify(v.satirlar[1])) throw new Error(`${i}: yeniden açılışta hücreler bozuldu`);
        if (v.hizalar && JSON.stringify(tablo2.hizalar) !== JSON.stringify(v.hizalar)) throw new Error(`${i}: yeniden açılışta hizalama kayboldu`);
        const html = await htmlAktarimiUret();
        if (!html.includes(v.satirlar[1][0].replace(/<[^>]+>/g, ''))) throw new Error(`${i}: HTML çıktısında hücre metni yok`);
      }
      finally {
        await cagir('sil', { id: r.id });
      }
    }
    await sayfaAc(testId, { kaydetOnce: false });
    not('4 tablo varyasyonu hizalama, boş hücre ve inline kod ile birebir');
  });

  await guvenli('84-orta-gorsel-tablo', 'Görsel ve tablonun orta hizası Markdown turunda korunuyor', async () => {
    const damga = String(Date.now());
    const r = await cagir('yeni', { ustKlasor: null, ad: `ORTA GORSEL ${damga}`, markdown: ' ' });
    try {
      const cv = document.createElement('canvas');
      cv.width = 120; cv.height = 60;
      const cx = cv.getContext('2d');
      cx.fillStyle = '#3b6ea8'; cx.fillRect(0, 0, 120, 60);
      const g = await cagir('gorselKaydet', {
        id: r.id, veriUrl: cv.toDataURL('image/png'), ad: 'orta.png', bolumBasligi: ''
      });
      const md = [
        `<center>![](${g.yol}){120x60}</center>`,
        '<center>| A | B |</center>',
        '<center>| --- | --- |</center>',
        '<center>| 1 | 2 |</center>',
        ''
      ].join('\n');
      await cagir('kaydet', { id: r.id, govde: md, ustbilgi: {}, otomatikAd: false });
      await sayfaAc(r.id, { kaydetOnce: false });
      const gorsel = durum.bloklar.find((b) => b.t === 'gorsel');
      const tablo = durum.bloklar.find((b) => b.t === 'tablo');
      if (!gorsel || gorsel.orta !== true) throw new Error('Görsel orta bayrağı okunamadı');
      if (!tablo || tablo.orta !== true) throw new Error('Tablo orta bayrağı okunamadı');
      const img = $('#editor img');
      if (!img || !(img.getAttribute('src') || '').startsWith('http://nd.dosya/')) throw new Error('Görsel adresi bozuldu');
      const md1 = bloklariMarkdown(durum.bloklar);
      if (!md1.includes('<center>![](') || !md1.includes('<center>| A | B |</center>')) throw new Error('Orta sarmalayıcı geri yazılmadı');
      await kaydet(true);
      await sayfaAc(r.id, { kaydetOnce: false });
      if (bloklariMarkdown(durum.bloklar) !== md1) throw new Error('Orta hizalı görsel/tablo turu değişti');
      const html = await htmlAktarimiUret();
      if (!html.includes('text-align:center')) throw new Error('HTML çıktısında orta hizalama yok');
      not('Görsel ve tablo orta hizası DOM, kayıt ve HTML çıktısında korundu');
    }
    finally {
      await cagir('sil', { id: r.id });
      await sayfaAc(testId, { kaydetOnce: false });
    }
  });

  await guvenli('85-bicim-ve-uygulama-kisayollari', 'Ctrl+B/I/E/Alt+H/Shift+X ve uygulama kısayolları', async () => {
    const bekle = (ms) => new Promise((coz) => setTimeout(coz, ms));
    if (durum.aktifId !== testId) await sayfaAc(testId, { kaydetOnce: false });
    while ($('#modalKatman').classList.contains('acik')) {
      if (durum.aktifModal) durum.aktifModal.kapat(); else break;
    }
    bulKapat();
    const idx = durum.bloklar.findIndex((b) => b.t === 'p');
    if (idx < 0) throw new Error('Deneme paragrafı yok');
    const asıl = JSON.parse(JSON.stringify(durum.bloklar[idx]));
    const varyasyonlar = [
      { key: 'b', ctrl: true, kalip: /<(b|strong)>/, mdKalip: /\*\*deneme\*\*/ },
      { key: 'i', ctrl: true, kalip: /<(i|em)>/, mdKalip: /(?<!\*)\*deneme\*(?!\*)/ },
      { key: 'e', ctrl: true, kalip: /<code>/, mdKalip: /`deneme`/ },
      { key: 'h', ctrl: true, alt: true, kalip: /<mark>/, mdKalip: /==deneme==/ },
      { key: 'x', ctrl: true, shift: true, kalip: /<(s|strike)>/, mdKalip: /~~deneme~~/ }
    ];
    try {
      for (const v of varyasyonlar) {
        durum.bloklar[idx].html = 'deneme';
        editorCiz();
        const alan = $$('#editor .blok').find((el) => Number(el.dataset.idx) === idx);
        const duzenlenebilir = alan && alan.querySelector('[contenteditable="true"]');
        if (!duzenlenebilir) throw new Error(`${v.key}: düzenlenebilir alan yok`);
        const aralik = document.createRange();
        aralik.selectNodeContents(duzenlenebilir);
        const sec = window.getSelection();
        sec.removeAllRanges(); sec.addRange(aralik);
        duzenlenebilir.focus();
        duzenlenebilir.dispatchEvent(new KeyboardEvent('keydown', {
          key: v.key, ctrlKey: !!v.ctrl, altKey: !!v.alt, shiftKey: !!v.shift, bubbles: true, cancelable: true
        }));
        await bekle(0);
        if (!v.kalip.test(durum.bloklar[idx].html || '')) {
          throw new Error(`${v.key}: biçim uygulanmadı (${durum.bloklar[idx].html})`);
        }
        const md = bloklariMarkdown(durum.bloklar).split('\n').find((satir) => satir.includes('deneme')) || '';
        if (!v.mdKalip.test(md)) throw new Error(`${v.key}: Markdown çıktısında biçim yok (${md})`);
      }
      document.dispatchEvent(new KeyboardEvent('keydown', { key: 'f', ctrlKey: true, bubbles: true }));
      if (!bulKutusu || !bulKutusu.classList.contains('acik')) throw new Error('Ctrl+F bul çubuğunu açmadı');
      bulKapat();
      document.dispatchEvent(new KeyboardEvent('keydown', { key: 'p', ctrlKey: true, bubbles: true }));
      if (!$('#modalKatman').classList.contains('acik')) throw new Error('Ctrl+P bulucuyu açmadı');
      if (durum.aktifModal) durum.aktifModal.kapat();
      document.dispatchEvent(new KeyboardEvent('keydown', { key: '/', ctrlKey: true, bubbles: true }));
      if (!$('#modalKatman').classList.contains('acik')) throw new Error('Ctrl+/ kısayol penceresini açmadı');
      if (durum.aktifModal) durum.aktifModal.kapat();
      document.dispatchEvent(new KeyboardEvent('keydown', { key: 'y', ctrlKey: true, altKey: true, bubbles: true }));
      await bekle(30);
      if (!$('#modalKatman').classList.contains('acik')) throw new Error('Ctrl+Alt+Y geçmişi açmadı');
      if (durum.aktifModal) durum.aktifModal.kapat();
      const gercekPrint = window.print;
      let printSayisi = 0;
      window.print = () => { printSayisi++; };
      try {
        document.dispatchEvent(new KeyboardEvent('keydown', { key: 'e', ctrlKey: true, shiftKey: true, bubbles: true }));
        await bekle(120);
        const sinifVardi = document.body.classList.contains('yazdirma');
        await bekle(700);
        const sinifKaldi = document.body.classList.contains('yazdirma');
        if (printSayisi !== 1 || !sinifVardi) throw new Error('Ctrl+Shift+E yazdırmayı başlatmadı');
        if (sinifKaldi) throw new Error('Yazdırma sınıfı kaldırılmadı');
      }
      finally {
        window.print = gercekPrint;
        document.body.classList.remove('yazdirma');
      }
      not('5 biçim kısayolu ve 5 uygulama kısayolu çalıştı');
    }
    finally {
      durum.bloklar[idx] = asıl;
      durum.geri = []; durum.ileri = [];
      durum.kirli = false;
      editorCiz();
      bulKapat();
      if (durum.aktifModal) durum.aktifModal.kapat();
      document.body.classList.remove('yazdirma');
    }
  });

  await guvenli('86-aktarim-uzanti-ve-pdf', 'HTML/Markdown dışa aktarma adları ve PDF yolu', async () => {
    const asilSayfa = durum.sayfa;
    try {
      durum.sayfa = Object.assign({}, asilSayfa, { ad: 'A:B*C?D' });
      const mdAd = dosyaAdi('md');
      const htmlAd = dosyaAdi('html');
      if (mdAd !== 'A-B-C-D.md' || htmlAd !== 'A-B-C-D.html') throw new Error(`Geçersiz dosya adı: ${mdAd} / ${htmlAd}`);
      const rHtml = await disaAktar('html');
      if (!rHtml || !rHtml.yol || !rHtml.yol.endsWith('.html') || rHtml.yol.endsWith('.html.html')) throw new Error('HTML çıktı uzantısı bozuldu');
      const rMd = await disaAktar('md');
      if (!rMd || !rMd.yol || !rMd.yol.endsWith('.md') || rMd.yol.endsWith('.md.md')) throw new Error('Markdown çıktı uzantısı bozuldu');
      const html = await htmlAktarimiUret();
      if (!html.includes('<html lang="tr">')) throw new Error('HTML çıktısı Türkçe değil');
      if (durum.koyuTema && !html.includes('#8fb8eb')) throw new Error('Koyu tema bağlantı rengi yok');
      if (!durum.koyuTema && !html.includes('#2e5e80')) throw new Error('Açık tema bağlantı rengi yok');
      not('Aktarım adları temizlendi, uzantılar tek ve tema rengi doğru');
    }
    finally { durum.sayfa = asilSayfa; }
  });

  await guvenli('87-modal-kapatma-davranislari', 'Modal Esc, dış tıklama, ✕ ve üst üste açma', async () => {
    const bekle = (ms) => new Promise((coz) => setTimeout(coz, ms));
    const m1 = modalAc({ baslik: 'Esc denemesi' });
    document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true }));
    if ($('#modalKatman').classList.contains('acik')) throw new Error('Escape modalı kapatmadı');
    let soruSonucu = null;
    onaySor('Dış tıklama', 'Kapatılacak mı?', 'Tamam').then((v) => { soruSonucu = v; });
    await bekle(0);
    $('#modalKatman').dispatchEvent(new PointerEvent('pointerdown', { bubbles: true }));
    await bekle(0);
    if (soruSonucu !== false) throw new Error('Dış tıklama onayı kapatmadı');
    const m2 = modalAc({ baslik: '✕ denemesi' });
    const kapat = $('#modalKatman .kapat');
    if (!kapat || kapat.textContent !== '✕') throw new Error('Kapat düğmesi yok');
    kapat.click();
    if (durum.aktifModal) throw new Error('✕ modalı kapatmadı');
    let metinSonucu = 'bekliyor';
    metinSor('Metin', 'abc').then((v) => { metinSonucu = v; });
    await bekle(0);
    document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true }));
    await bekle(0);
    if (metinSonucu !== null) throw new Error('metinSor Escape ile null dönmedi');
    modalAc({ baslik: 'Bir' });
    modalAc({ baslik: 'İki' });
    if ($$('#modalKatman .modal').length !== 1) throw new Error('Üst üste modal birikti');
    if (durum.aktifModal) durum.aktifModal.kapat();
    if ($$('#modalKatman .modal').length) throw new Error('Modal katmanı temizlenmedi');
    not('Modal kapatma yolları ve tek modal kuralı doğrulandı');
  });

  await guvenli('88-gorev-ve-uyari-renk-menu', 'Görev kutusu ve uyarı rengi sağ tık menüsü', async () => {
    const damga = String(Date.now());
    const r = await cagir('yeni', {
      ustKlasor: null,
      ad: `GOREV UYARI ${damga}`,
      markdown: ['- [ ] Görev denemesi', '> [!⚠ sarı] Dikkat', '> Uyarı içeriği', ''].join('\n')
    });
    try {
      await sayfaAc(r.id, { kaydetOnce: false });
      const gorevIdx = durum.bloklar.findIndex((b) => b.t === 'gorev');
      const uyariIdx = durum.bloklar.findIndex((b) => b.t === 'uyari');
      if (gorevIdx < 0 || uyariIdx < 0) throw new Error('Görev veya uyarı bloğu okunamadı');
      const kutu = $$('#editor .blok').find((el) => Number(el.dataset.idx) === gorevIdx);
      const kutuEl = kutu && kutu.querySelector('.kutu');
      if (!kutuEl) throw new Error('Görev kutusu çizilmedi');
      kutuEl.click();
      if (!durum.bloklar[gorevIdx].tamam) throw new Error('Görev kutusu durumu değişmedi');
      if (!bloklariMarkdown(durum.bloklar).includes('- [x] Görev denemesi')) throw new Error('Görev işareti Markdown çıktısında yok');
      await kaydet(true);
      await sayfaAc(r.id, { kaydetOnce: false });
      if (!durum.bloklar[gorevIdx].tamam) throw new Error('Görev işareti yeniden açılışta kayboldu');

      const baslik = $$('#editor .uyariBaslik')[0];
      if (!baslik) throw new Error('Uyarı başlığı çizilmedi');
      baslik.dispatchEvent(new MouseEvent('contextmenu', { bubbles: true, cancelable: true, clientX: 300, clientY: 200 }));
      const renkSatiri = [...$$('#menuKatman .oge')].find((el) => el.textContent.includes('Renk'));
      if (!renkSatiri) throw new Error('Renk menüsü açılmadı');
      renkSatiri.dispatchEvent(new MouseEvent('mouseenter', { bubbles: true }));
      const mavi = [...$$('#menuKatman .oge')].find((el) => el.textContent.trim() === 'Mavi');
      if (!mavi) throw new Error('Mavi renk seçeneği yok');
      mavi.click();
      if (durum.bloklar[uyariIdx].renk !== 'mavi') throw new Error('Uyarı rengi değişmedi');
      if (!bloklariMarkdown(durum.bloklar).includes('[!⚠ mavi]')) throw new Error('Uyarı rengi Markdown çıktısında yok');
      await kaydet(true);
      await sayfaAc(r.id, { kaydetOnce: false });
      if (durum.bloklar[uyariIdx].renk !== 'mavi') throw new Error('Uyarı rengi yeniden açılışta kayboldu');
      menuKapatEt();
      not('Görev kutusu ve uyarı rengi kayıt/yeniden açılışta korundu');
    }
    finally {
      menuKapatEt();
      await cagir('sil', { id: r.id });
      await sayfaAc(testId, { kaydetOnce: false });
    }
  });

  await guvenli('89-arama-turkce-ve-tema-dongusu', 'Türkçe küçük harf araması ve tema indeksi döngüsü', async () => {
    const bekle = (ms) => new Promise((coz) => setTimeout(coz, ms));
    const oncekiTema = durum.ayarlar.temaIndex || 0;
    try {
      const aramaIdx = durum.bloklar.findIndex((b) => b.t === 'p');
      const oncekiHtml = durum.bloklar[aramaIdx].html;
      durum.bloklar[aramaIdx].html = 'İSTANBUL istanbul';
      editorCiz();
      bulCubuguAc();
      bulAra('istanbul');
      const sayi = bulKutusu.querySelector('.bulSayi').textContent;
      if (!/^[1-9]\d* \/ [1-9]\d*$/.test(sayi)) throw new Error(`Büyük/küçük harf araması sonuç vermedi: ${sayi}`);
      const girdi = bulKutusu.querySelector('input');
      girdi.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', shiftKey: true, bubbles: true, cancelable: true }));
      const geriSayisi = bulKutusu.querySelector('.bulSayi').textContent;
      if (geriSayisi === sayi) throw new Error('Shift+Enter eşleşmeyi değiştirmedi');
      girdi.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', shiftKey: true, bubbles: true, cancelable: true }));
      if (bulKutusu.querySelector('.bulSayi').textContent !== sayi) throw new Error('Shift+Enter ilk eşleşmeye dönmedi');
      bulAra('zzzzz');
      if (bulKutusu.querySelector('.bulSayi').textContent !== 'yok') throw new Error('Sonuçsuz arama "yok" göstermedi');
      bulKapat();
      durum.bloklar[aramaIdx].html = oncekiHtml;
      editorCiz();

      temaDegistir(4);
      if (durum.ayarlar.temaIndex !== 0) throw new Error('Tema 4 sonrası 0\'a dönmedi');
      await bekle(0);
      const tema = temaListesi()[0];
      const arka = getComputedStyle(document.documentElement).getPropertyValue('--arka').trim();
      if (arka !== rgbYazi(tema.arka)) throw new Error(`Tema arka planı uygulanmadı: ${arka}`);
    }
    finally {
      durum.ayarlar.temaIndex = oncekiTema;
      temayiUygula();
      await cagir('ayarYaz', { anahtar: 'temaIndex', deger: oncekiTema });
      bulKapat();
      editorCiz();
    }
    not('tr-TR arama, geri/gitme ve tema döngüsü doğrulandı');
  });

  await guvenli('90-markdown-idempotence-matrisi', 'Markdown gidiş-dönüşü birleşik varyasyonlarda kararlı', async () => {
    const varyasyonlar = [
      { ad: 'bos', md: '' },
      { ad: 'bosluk', md: '   \n\n  ' },
      { ad: 'kacisli-baslik', md: '\\# Gerçek başlık değil\n\\- madde değil\n\\> alıntı değil\n\\| tablo değil\n' },
      { ad: 'cift-ters-egik', md: '\\\\<center>x\\\\</center>\n' },
      { ad: 'tek-ters-egik', md: '\\<center>x\\</center>\n' },
      { ad: 'satir-ici-kod-center', md: '`<center>` kod olarak kalır\n' },
      { ad: 'gorsel-alt-center', md: '![<center>](yol.png)\n' },
      { ad: 'eski-satir-ayirici', md: 'a</center><br><center>b\n' },
      { ad: 'ortali-bos-satir', md: '<center>a</center>\n<center></center>\n<center>b</center>\n' },
      { ad: 'tablo-bos-hucre', md: '|  | x |\n| --- | --- |\n| y |  |\n' },
      { ad: 'tablo-kod-boru', md: '| `\\` | x |\n| --- | --- |\n| a | b |\n' },
      { ad: 'tablo-hizalama', md: '| a | b |\n| :-- | --: |\n| 1 | 2 |\n' },
      { ad: 'kod-center', md: '```js {center}\n<center>x</center>\n```\n' },
      { ad: 'uzun-cit', md: '````\n<center>kod</center>\n```\nson\n````\n' },
      { ad: 'cit-sonrasi-center', md: '<center>```js\n<center>x</center>\n```\n<center>sonraki</center>\n' },
      { ad: 'uyari-center', md: '> [!⚠ sarı] <center>deneme</center>\n> ikinci satır\n' },
      { ad: 'gorev-center', md: '- [x] <center>görev</center>\n' },
      { ad: 'numarali-center', md: '1. <center>numara</center>\n' },
      { ad: 'gorsel-boyut-center', md: '<center>![alt](yol.png){12x34}</center>\n' },
      { ad: 'wiki-punto', md: '[[hedef|etiket]] <punto=20>büyük</punto>\n' },
      { ad: 'satir-ici-bicimler', md: '**a** *b* ~~c~~ `code` ==d==\n' },
      { ad: 'baglantilar', md: '[x](https://a.tld) https://b.tld [m](mailto:a@b.c)\n' },
      { ad: 'coklu-bos-satir', md: 'a\n\n\n b\n' },
      { ad: 'ayrac', md: '---\n' },
      { ad: 'alinti-cok-satir', md: '> alıntı\n> ikinci\n' },
      { ad: 'karisik', md: '# Başlık\n\n<center>orta <b>kalın</b></center>\n\n| A | B |\n| --- | --- |\n| `x|y` | z |\n\n```python\n<center>kod</center>\n```\n' }
    ];
    for (const v of varyasyonlar) {
      let bir = null;
      let iki = null;
      try {
        bir = bloklariMarkdown(markdownBloklara(v.md));
        iki = bloklariMarkdown(markdownBloklara(bir));
      } catch (hata) {
        not(`MATRIS90 ${v.ad}: çözümleme sırasında olağandışı durum`);
        throw new Error(`${v.ad}: çözümleme yapılamadı`);
      }
      if (iki !== bir) {
        not(`MATRIS90 ${v.ad}: ilk=${JSON.stringify(bir.slice(0, 500))} ikinci=${JSON.stringify(iki.slice(0, 500))}`);
        throw new Error(`${v.ad}: ikinci tur birinciyi değiştirdi`);
      }
    }
    not(`${varyasyonlar.length} markdown varyasyonu iki turda birebir`);
  });

  const genelDamga = String(Date.now());
  const kosulBekle = async (kosul, ms = 1500) => {
    const bas = Date.now();
    while (Date.now() - bas < ms) {
      if (kosul()) return true;
      await new Promise((r) => setTimeout(r, 40));
    }
    return !!kosul();
  };

  await guvenli('91-breadcrumb-tek-sayfa', 'Breadcrumb açık sayfayı bir kez gösteriyor, ev düğmesi çalışıyor', async () => {
    const ustAd = `EC UST ${genelDamga}`;
    const altAd = `EC ALT ${genelDamga}`;
    const ust = await cagir('yeni', { ustKlasor: null, ad: ustAd, markdown: '# Üst\n' });
    const alt = await cagir('yeni', { ustKlasor: ustAd, ad: altAd, markdown: '# Alt\n' });
    await agaciYenile(true);
    await sayfaAc(alt.id, { kaydetOnce: false });
    const dugmeler = $$('#yol button');
    if (dugmeler.length !== 3) throw new Error(`Breadcrumb düğme sayısı ${dugmeler.length}`);
    if (dugmeler[0].textContent.trim() !== '⌂') throw new Error('Ev düğmesi yok');
    if (dugmeler[2].textContent.trim() !== altAd) throw new Error(`Son düğme yanlış: ${dugmeler[2].textContent}`);
    if (dugmeler[2].disabled !== true) throw new Error('Açık sayfa düğmesi tıklanabilir durumda');
    dugmeler[0].click();
    await kosulBekle(() => durum.mod === 'ana');
    if (durum.mod !== 'ana') throw new Error('Ev düğmesi ana sayfaya dönmedi');
    await cagir('sil', { id: alt.id });
    await cagir('sil', { id: ust.id });
    await agaciYenile(true);
    await sayfaAc(testId, { kaydetOnce: false });
    not('Breadcrumb tek sayfa ve ev düğmesi doğru');
  });

  await guvenli('92-es-adli-baglanti', 'Aynı adlı sayfalarda yol nitelikli bağlantı doğru sayfayı açıyor', async () => {
    const a = await cagir('yeni', { ustKlasor: `BAG A ${genelDamga}`, ad: 'Toplantı', markdown: '# A\n' });
    const b = await cagir('yeni', { ustKlasor: `BAG B ${genelDamga}`, ad: 'Toplantı', markdown: '# B\n' });
    await agaciYenile(true);
    const dugum = agacDuzListe().find((x) => x.d.id === b.id);
    if (!dugum) throw new Error('B sayfası ağaçta bulunamadı');
    const metin = sayfaBaglantisiMetni(dugum.d);
    if (metin !== dugum.d.klasor) throw new Error(`Belirsiz bağlantı üretildi: ${metin}`);
    await sayfaAc(testId, { kaydetOnce: false });
    sayfaBaglantisiniAc(metin);
    await kosulBekle(() => durum.aktifId === b.id);
    if (durum.aktifId !== b.id) throw new Error(`Yanlış sayfa açıldı: ${durum.aktifId}`);
    await cagir('sil', { id: b.id });
    await cagir('sil', { id: a.id });
    await agaciYenile(true);
    await sayfaAc(testId, { kaydetOnce: false });
    not('Aynı adlı sayfalar için bağlantı ayırt edici');
  });

  await guvenli('93-hizli-bulucu-gecikme', 'Bekleyen arama Enter ile uygulanıyor', async () => {
    const ad = `BULUCU ${genelDamga}`;
    const r = await cagir('yeni', { ustKlasor: null, ad, markdown: '# Bulucu\n' });
    await agaciYenile(true);
    await sayfaAc(testId, { kaydetOnce: false });
    hizliBulucu();
    const girdi = $$('.modal .alan')[0];
    if (!girdi) throw new Error('Bulucu girdisi yok');
    girdi.value = ad;
    girdi.dispatchEvent(new Event('input', { bubbles: true }));
    girdi.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', bubbles: true, cancelable: true }));
    await kosulBekle(() => durum.aktifId === r.id);
    if (durum.aktifId !== r.id) throw new Error(`Bekleyen arama uygulanmadı: ${durum.aktifId}`);
    await cagir('sil', { id: r.id });
    await agaciYenile(true);
    await sayfaAc(testId, { kaydetOnce: false });
    not('Hızlı bulucu klavyesi son sorguyu işliyor');
  });

  await guvenli('94-coklu-gorsel-yapistirma', 'Birden fazla görsel imleç sırasıyla ekleniyor', async () => {
    await sayfaAc(testId, { kaydetOnce: false });
    const cv = document.createElement('canvas');
    cv.width = 60; cv.height = 40;
    cv.getContext('2d').fillRect(0, 0, 60, 40);
    const blob = await (await fetch(cv.toDataURL('image/png'))).blob();
    const dt = new DataTransfer();
    dt.items.add(new File([blob], `pasta-a-${genelDamga}.png`, { type: 'image/png' }));
    dt.items.add(new File([blob], `pasta-b-${genelDamga}.png`, { type: 'image/png' }));
    editor.dispatchEvent(new ClipboardEvent('paste', { clipboardData: dt, bubbles: true, cancelable: true }));
    await kosulBekle(() => durum.bloklar.filter((b) => b.t === 'gorsel' && (b.alt || '').startsWith('pasta-')).length >= 2);
    const eklenen = durum.bloklar.filter((b) => b.t === 'gorsel' && (b.alt || '').startsWith('pasta-'));
    if (eklenen.length !== 2) throw new Error(`İki görsel eklenmedi: ${eklenen.length}`);
    if (eklenen[0].alt !== `pasta-a-${genelDamga}.png` || eklenen[1].alt !== `pasta-b-${genelDamga}.png`) {
      throw new Error(`Görsel sırası yanlış: ${eklenen.map((b) => b.alt).join(',')}`);
    }
    const dt2 = new DataTransfer();
    dt2.items.add(new File(['x'], 'gorsel-degil.txt', { type: 'text/plain' }));
    const olay = new DragEvent('drop', { dataTransfer: dt2, bubbles: true, cancelable: true });
    editor.dispatchEvent(olay);
    if (!olay.defaultPrevented) throw new Error('Görsel olmayan dosya bırakması engellenmedi');
    if (durum.aktifId !== testId) throw new Error('Görsel olmayan bırakma sayfayı değiştirdi');
    not('Çoklu görsel yapıştırma ve görsel olmayan drop doğru');
  });

  await guvenli('95-farkli-klasor-tasima-sirasi', 'Farklı klasöre taşımada sıra korunuyor ve hedef klasör açılıyor', async () => {
    const ustAd = `TASI ${genelDamga}`;
    const p1 = await cagir('yeni', { ustKlasor: ustAd, ad: 'P1', markdown: '# P1\n' });
    await cagir('yeni', { ustKlasor: ustAd, ad: 'P2', markdown: '# P2\n' });
    const tasinanAd = `TASINAN ${genelDamga}`;
    const tasinan = await cagir('yeni', { ustKlasor: null, ad: tasinanAd, markdown: '# T\n' });
    await agaciYenile(true);
    durum.acikKlasorler.delete(ustAd);
    await tasiVeAc(tasinan.id, ustAd, p1.id);
    if (!durum.acikKlasorler.has(ustAd)) throw new Error('Hedef klasör açılmadı');
    const klasor = durum.agac.find((d) => d.klasor === ustAd && !d.id);
    if (!klasor) throw new Error('Hedef klasör ağaçta yok');
    const adlar = (klasor.cocuklar || []).map((d) => d.ad);
    const i = adlar.indexOf('P1');
    if (i < 0 || adlar[i + 1] !== tasinanAd) throw new Error(`Taşıma sırası beklenmedi: ${adlar.join(',')}`);
    const tasinanDugum = agacDuzListe().find((x) => x.d.sayfa && x.d.ad === tasinanAd);
    if (tasinanDugum && tasinanDugum.d.id) await cagir('sil', { id: tasinanDugum.d.id });
    await cagir('sil', { id: p1.id });
    await agaciYenile(true);
    await sayfaAc(testId, { kaydetOnce: false });
    not('Farklı klasöre taşımada bırakma konumu ve klasör görünümü korundu');
  });

  not('TÜM TESTLER TAMAM');
  await adim('TAMAM', 'Tüm özellikler tek tek test edildi');
}
